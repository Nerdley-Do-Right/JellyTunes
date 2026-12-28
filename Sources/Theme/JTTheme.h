#import <UIKit/UIKit.h>

@interface JTTheme : NSObject

@property (nonatomic, copy) NSString *name;
@property (nonatomic, strong) UIColor *navBarTopColor;
@property (nonatomic, strong) UIColor *navBarBottomColor;
@property (nonatomic, strong) UIColor *navBarTextColor;

@property (nonatomic, strong) UIColor *tabBarTopColor;
@property (nonatomic, strong) UIColor *tabBarBottomColor;
@property (nonatomic, strong) UIColor *tabBarTintColor;

@property (nonatomic, strong) UIColor *backgroundColor;
@property (nonatomic, strong) UIColor *cellBackgroundColor;
@property (nonatomic, strong) UIColor *cellSeparatorColor;
@property (nonatomic, strong) UIColor *primaryTextColor;
@property (nonatomic, strong) UIColor *secondaryTextColor;
@property (nonatomic, strong) UIColor *accentColor;

@property (nonatomic, strong) UIColor *miniPlayerTopColor;
@property (nonatomic, strong) UIColor *miniPlayerBottomColor;

@property (nonatomic, assign) BOOL isDarkTheme;
@property (nonatomic, assign) BOOL isRainbowTheme;

+ (instancetype)currentTheme;

+ (NSArray *)allThemes;

@end
