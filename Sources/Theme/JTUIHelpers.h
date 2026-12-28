#import <UIKit/UIKit.h>
#import "JTTheme.h"

@interface JTUIHelpers : NSObject

+ (BOOL)isIPad;

+ (void)configureClassicViewController:(UIViewController *)vc;

+ (UIImage *)glossyBarImageWithTopColor:(UIColor *)topColor
                            bottomColor:(UIColor *)bottomColor
                                 height:(CGFloat)height;

+ (UIImage *)glossyRainbowBarImageWithHeight:(CGFloat)height darkOverlay:(CGFloat)darkOverlay;

+ (void)applyThemeToNavigationBar:(UINavigationBar *)navBar;

+ (void)applyThemeToTabBar:(UITabBar *)tabBar;

+ (void)applyThemeToTableView:(UITableView *)tableView;

+ (void)styleCell:(UITableViewCell *)cell;
+ (void)styleCell:(UITableViewCell *)cell enabled:(BOOL)enabled;

+ (UIView *)headerViewWithTitle:(NSString *)title forTableView:(UITableView *)tableView;

+ (UIButton *)makeGlossyButtonWithTitle:(NSString *)title
                               topColor:(UIColor *)topColor
                            bottomColor:(UIColor *)bottomColor;

+ (void)showAlertWithTitle:(NSString *)title message:(NSString *)message;

+ (UIImage *)tabBarIconNamed:(NSString *)name;

+ (UIImage *)playerIconNamed:(NSString *)name color:(UIColor *)color;

@end
