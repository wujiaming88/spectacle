#import <Expecta/Expecta.h>
#import <Specta/Specta.h>
#import <ServiceManagement/ServiceManagement.h>

#import "SpectacleLoginItemHelper.h"

// 用替身隔离系统登录项；测试不得注册、注销用户的真实启动项。
@interface SpectacleTestLoginService : NSObject
@property (nonatomic) SMAppServiceStatus status;
@property (nonatomic) BOOL fails;
@property (nonatomic) NSUInteger registrationCount;
@property (nonatomic) NSUInteger unregistrationCount;
@end

@implementation SpectacleTestLoginService
- (BOOL)registerAndReturnError:(NSError **)error
{
  self.registrationCount++;
  if (self.fails) {
    *error = [NSError errorWithDomain:@"SpectacleLoginTest" code:1 userInfo:nil];
    return NO;
  }
  self.status = SMAppServiceStatusEnabled;
  return YES;
}
- (BOOL)unregisterAndReturnError:(NSError **)error
{
  self.unregistrationCount++;
  if (self.fails) {
    *error = [NSError errorWithDomain:@"SpectacleLoginTest" code:2 userInfo:nil];
    return NO;
  }
  self.status = SMAppServiceStatusNotRegistered;
  return YES;
}
@end

static SpectacleTestLoginService *testService;
static BOOL legacyLoginItemEnabled;

@interface SpectacleTestLoginItemHelper : SpectacleLoginItemHelper
@end
@implementation SpectacleTestLoginItemHelper
+ (SMAppService *)loginItemService API_AVAILABLE(macos(13.0))
{
  return (SMAppService *)testService;
}
+ (BOOL)isLegacyLoginItemEnabledForBundle:(NSBundle *)bundle
{
  return legacyLoginItemEnabled;
}
+ (void)enableLegacyLoginItemForBundle:(NSBundle *)bundle
{
  legacyLoginItemEnabled = YES;
}
+ (void)disableLegacyLoginItemForBundle:(NSBundle *)bundle
{
  legacyLoginItemEnabled = NO;
}
@end

SpecBegin(SpectacleLoginItemHelper)
describe(@"modern login item compatibility", ^{
  beforeEach(^{
    testService = [SpectacleTestLoginService new];
    testService.status = SMAppServiceStatusNotRegistered;
    legacyLoginItemEnabled = NO;
  });

  it(@"preserves an existing legacy login item without registering a duplicate", ^{
    legacyLoginItemEnabled = YES;
    NSError *error = nil;
    expect([SpectacleTestLoginItemHelper isLoginItemEnabledForBundle:NSBundle.mainBundle]).to.beTruthy();
    BOOL succeeded = [SpectacleTestLoginItemHelper setLoginItemEnabled:YES forBundle:NSBundle.mainBundle error:&error];
    expect(succeeded).to.beTruthy();
    expect(testService.registrationCount).to.equal(0);
    expect(error).to.beNil();
  });

  it(@"registers once and unregisters on modern macOS", ^{
    if (@available(macOS 13.0, *)) {
      NSError *error = nil;
      BOOL succeeded = [SpectacleTestLoginItemHelper setLoginItemEnabled:YES forBundle:NSBundle.mainBundle error:&error];
      expect(succeeded).to.beTruthy();
      succeeded = [SpectacleTestLoginItemHelper setLoginItemEnabled:YES forBundle:NSBundle.mainBundle error:&error];
      expect(succeeded).to.beTruthy();
      expect(testService.registrationCount).to.equal(1);
      expect([SpectacleTestLoginItemHelper isLoginItemEnabledForBundle:NSBundle.mainBundle]).to.beTruthy();
      succeeded = [SpectacleTestLoginItemHelper setLoginItemEnabled:NO forBundle:NSBundle.mainBundle error:&error];
      expect(succeeded).to.beTruthy();
      expect(testService.unregistrationCount).to.equal(1);
      expect([SpectacleTestLoginItemHelper isLoginItemEnabledForBundle:NSBundle.mainBundle]).to.beFalsy();
    }
  });

  it(@"does not retry a registration that is waiting for user approval", ^{
    if (@available(macOS 13.0, *)) {
      testService.status = SMAppServiceStatusRequiresApproval;
      NSError *error = nil;
      expect([SpectacleTestLoginItemHelper isLoginItemEnabledForBundle:NSBundle.mainBundle]).to.beTruthy();
      BOOL succeeded = [SpectacleTestLoginItemHelper setLoginItemEnabled:YES forBundle:NSBundle.mainBundle error:&error];
      expect(succeeded).to.beTruthy();
      expect(testService.registrationCount).to.equal(0);
    }
  });

  it(@"propagates registration errors without enabling a legacy fallback", ^{
    if (@available(macOS 13.0, *)) {
      testService.fails = YES;
      NSError *error = nil;
      BOOL succeeded = [SpectacleTestLoginItemHelper setLoginItemEnabled:YES forBundle:NSBundle.mainBundle error:&error];
      expect(succeeded).to.beFalsy();
      expect(error.code).to.equal(1);
      expect(legacyLoginItemEnabled).to.beFalsy();
    }
  });

  it(@"preserves existing login state if unregistering fails", ^{
    if (@available(macOS 13.0, *)) {
      testService.status = SMAppServiceStatusEnabled;
      testService.fails = YES;
      legacyLoginItemEnabled = YES;
      NSError *error = nil;
      BOOL succeeded = [SpectacleTestLoginItemHelper setLoginItemEnabled:NO forBundle:NSBundle.mainBundle error:&error];
      expect(succeeded).to.beFalsy();
      expect(error.code).to.equal(2);
      expect(legacyLoginItemEnabled).to.beTruthy();
      expect([SpectacleTestLoginItemHelper isLoginItemEnabledForBundle:NSBundle.mainBundle]).to.beTruthy();
    }
  });
});
SpecEnd
