#import "SpectacleLoginItemHelper.h"

#import <ServiceManagement/ServiceManagement.h>

@implementation SpectacleLoginItemHelper

+ (SMAppService *)loginItemService API_AVAILABLE(macos(13.0))
{
  return SMAppService.mainAppService;
}

+ (BOOL)isLoginItemEnabledForBundle:(NSBundle *)bundle
{
  if (@available(macOS 13.0, *)) {
    if ([bundle.bundlePath isEqualToString:NSBundle.mainBundle.bundlePath]) {
      SMAppServiceStatus status = self.loginItemService.status;
      if (status == SMAppServiceStatusEnabled || status == SMAppServiceStatusRequiresApproval) {
        return YES;
      }
    }
  }
  // 升级后仍识别用户原有的登录项，不在启动时自动迁移或删除。
  return [self isLegacyLoginItemEnabledForBundle:bundle];
}

+ (BOOL)setLoginItemEnabled:(BOOL)enabled forBundle:(NSBundle *)bundle error:(NSError **)error
{
  if (@available(macOS 13.0, *)) {
    if ([bundle.bundlePath isEqualToString:NSBundle.mainBundle.bundlePath]) {
      SMAppService *service = self.loginItemService;
      if (enabled) {
        if (service.status == SMAppServiceStatusEnabled || service.status == SMAppServiceStatusRequiresApproval) {
          return YES;
        }
        // 保留已有登录项，避免升级后重复注册或改变用户启动设置。
        if ([self isLegacyLoginItemEnabledForBundle:bundle]) {
          return YES;
        }
        if (![service registerAndReturnError:error]) {
          return NO;
        }
        if (service.status == SMAppServiceStatusRequiresApproval) {
          [SMAppService openSystemSettingsLoginItems];
        }
        return YES;
      }
      if (service.status != SMAppServiceStatusNotRegistered
          && ![service unregisterAndReturnError:error]) {
        return NO;
      }
    }
  }
  if (enabled) {
    [self enableLegacyLoginItemForBundle:bundle];
  } else {
    [self disableLegacyLoginItemForBundle:bundle];
  }
  BOOL success = [self isLegacyLoginItemEnabledForBundle:bundle] == enabled;
  if (!success && error) {
    *error = [NSError errorWithDomain:NSCocoaErrorDomain code:NSFileWriteUnknownError userInfo:@{
      NSLocalizedDescriptionKey: @"Unable to change the login item. Please check System Settings."
    }];
  }
  return success;
}

+ (void)enableLoginItemForBundle:(NSBundle *)bundle
{
  NSError *error = nil;
  if (![self setLoginItemEnabled:YES forBundle:bundle error:&error]) {
    NSLog(@"Unable to enable login item: %@", error);
  }
}

+ (void)disableLoginItemForBundle:(NSBundle *)bundle
{
  NSError *error = nil;
  if (![self setLoginItemEnabled:NO forBundle:bundle error:&error]) {
    NSLog(@"Unable to disable login item: %@", error);
  }
}

// 旧系统及已有登录项仍需要 LSSharedFileList；仅对兼容代码抑制弃用警告。
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"

+ (BOOL)isLegacyLoginItemEnabledForBundle:(NSBundle *)bundle
{
  LSSharedFileListRef sharedFileList = LSSharedFileListCreate(NULL, kLSSharedFileListSessionLoginItems, NULL);
  NSString *applicationPath = bundle.bundlePath;
  BOOL result = NO;
  if (sharedFileList) {
    UInt32 seedValue;
    NSArray *sharedFileListArray = CFBridgingRelease(LSSharedFileListCopySnapshot(sharedFileList, &seedValue));
    for (id sharedFile in sharedFileListArray) {
      LSSharedFileListItemRef sharedFileListItem = (__bridge LSSharedFileListItemRef)sharedFile;
      CFURLRef applicationPathURL = NULL;
      LSSharedFileListItemResolve(sharedFileListItem, 0, (CFURLRef *)&applicationPathURL, NULL);
      if (applicationPathURL != NULL) {
        NSString *resolvedApplicationPath = [(__bridge NSURL *)applicationPathURL path];
        CFRelease(applicationPathURL);
        if ([resolvedApplicationPath compare:applicationPath] == NSOrderedSame) {
          result = YES;
          break;
        }
      }
    }
    CFRelease(sharedFileList);
  } else {
    NSLog(@"Unable to create the shared file list.");
  }
  return result;
}

+ (void)enableLegacyLoginItemForBundle:(NSBundle *)bundle
{
  LSSharedFileListRef sharedFileList = LSSharedFileListCreate(NULL, kLSSharedFileListSessionLoginItems, NULL);
  NSString *applicationPath = bundle.bundlePath;
  NSURL *applicationPathURL = [NSURL fileURLWithPath:applicationPath];
  if (sharedFileList) {
    LSSharedFileListItemRef sharedFileListItem = LSSharedFileListInsertItemURL(sharedFileList,
                                                                               kLSSharedFileListItemLast,
                                                                               NULL,
                                                                               NULL,
                                                                               (__bridge CFURLRef)applicationPathURL,
                                                                               NULL,
                                                                               NULL);
    if (sharedFileListItem) {
      CFRelease(sharedFileListItem);
    }
    CFRelease(sharedFileList);
  } else {
    NSLog(@"Unable to create the shared file list.");
  }
}

+ (void)disableLegacyLoginItemForBundle:(NSBundle *)bundle
{
  LSSharedFileListRef sharedFileList = LSSharedFileListCreate(NULL, kLSSharedFileListSessionLoginItems, NULL);
  NSString *applicationPath = bundle.bundlePath;
  if (sharedFileList) {
    UInt32 seedValue;
    NSArray *sharedFileListArray = CFBridgingRelease(LSSharedFileListCopySnapshot(sharedFileList, &seedValue));
    for (id sharedFile in sharedFileListArray) {
      LSSharedFileListItemRef sharedFileListItem = (__bridge LSSharedFileListItemRef)sharedFile;
      CFURLRef applicationPathURL;
      if (LSSharedFileListItemResolve(sharedFileListItem, 0, &applicationPathURL, NULL) == noErr) {
        NSString *resolvedApplicationPath = [(__bridge NSURL *)applicationPathURL path];
        if ([resolvedApplicationPath compare:applicationPath] == NSOrderedSame) {
          LSSharedFileListItemRemove(sharedFileList, sharedFileListItem);
        }
        CFRelease(applicationPathURL);
      }
    }
    CFRelease(sharedFileList);
  } else {
    NSLog(@"Unable to create the shared file list.");
  }
}

#pragma clang diagnostic pop

@end
