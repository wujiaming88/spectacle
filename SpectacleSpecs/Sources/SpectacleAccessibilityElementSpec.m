#import <Expecta/Expecta.h>
#import <Specta/Specta.h>
#include <unistd.h>

#import "SpectacleAccessibilityElement.h"

// 仅向测试暴露已有的私有 setter，不扩大生产接口。
@interface SpectacleAccessibilityElement (CompatibilityTesting)
- (void)setUnderlyingElement:(AXUIElementRef)element;
@end

SpecBegin(SpectacleAccessibilityElement)
describe(@"unavailable accessibility windows", ^{
  it(@"returns CGRectNull when no window element is available", ^{
    expect(CGRectIsNull([[SpectacleAccessibilityElement new] rectOfElement])).to.beTruthy();
  });

  it(@"ignores reads and writes after an element is cleared", ^{
    SpectacleAccessibilityElement *element = [SpectacleAccessibilityElement new];
    AXUIElementRef application = AXUIElementCreateApplication(getpid());
    [element setUnderlyingElement:application];
    // 重复赋值和清空都不应释放仍在使用的引用或解引用空指针。
    CFRelease(application);
    [element setUnderlyingElement:application];
    [element setUnderlyingElement:NULL];
    [element setRectOfElement:CGRectMake(10, 20, 100, 200)];
    expect([element elementWithAttribute:kAXFocusedWindowAttribute]).to.beNil();
    expect([element isSheet]).to.beFalsy();
    expect([element isSystemDialog]).to.beFalsy();
    expect(CGRectIsNull([element rectOfElement])).to.beTruthy();
  });

  it(@"returns CGRectNull for an application element without window geometry", ^{
    SpectacleAccessibilityElement *element = [SpectacleAccessibilityElement new];
    AXUIElementRef application = AXUIElementCreateApplication(getpid());
    [element setUnderlyingElement:application];
    CFRelease(application);
    expect(CGRectIsNull([element rectOfElement])).to.beTruthy();
  });
});
SpecEnd
