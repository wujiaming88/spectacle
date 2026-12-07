#import <Foundation/Foundation.h>

@interface SpectacleLoginItemHelper : NSObject

+ (BOOL)isLoginItemEnabledForBundle:(NSBundle *)bundle;

+ (BOOL)setLoginItemEnabled:(BOOL)enabled forBundle:(NSBundle *)bundle error:(NSError **)error;

+ (void)enableLoginItemForBundle:(NSBundle *)bundle;
+ (void)disableLoginItemForBundle:(NSBundle *)bundle;

@end
