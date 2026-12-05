#import "JTTheme.h"
#import "JTSettings.h"

static UIColor *JTRGB(CGFloat r, CGFloat g, CGFloat b) {
    return [UIColor colorWithRed:r/255.0 green:g/255.0 blue:b/255.0 alpha:1.0];
}

@implementation JTTheme

+ (NSArray *)allThemes {
    static NSArray *themes = nil;
    static dispatch_once_t onceToken;

    dispatch_once(&onceToken, ^{

        JTTheme *classicBlue = [[JTTheme alloc] init];
        classicBlue.name = @"Classic iOS 6 Blue";
        classicBlue.navBarTopColor = JTRGB(132, 160, 198);
        classicBlue.navBarBottomColor = JTRGB(72, 106, 154);
        classicBlue.navBarTextColor = [UIColor whiteColor];
        classicBlue.tabBarTopColor = JTRGB(54, 54, 54);
        classicBlue.tabBarBottomColor = JTRGB(20, 20, 20);
        classicBlue.tabBarTintColor = JTRGB(90, 175, 255);
        classicBlue.backgroundColor = JTRGB(218, 222, 229);
        classicBlue.cellBackgroundColor = [UIColor whiteColor];
        classicBlue.cellSeparatorColor = JTRGB(200, 204, 212);
        classicBlue.primaryTextColor = JTRGB(24, 28, 34);
        classicBlue.secondaryTextColor = JTRGB(102, 108, 118);
        classicBlue.accentColor = JTRGB(42, 98, 178);
        classicBlue.miniPlayerTopColor = JTRGB(70, 76, 86);
        classicBlue.miniPlayerBottomColor = JTRGB(36, 40, 48);
        classicBlue.isDarkTheme = NO;

        JTTheme *midnight = [[JTTheme alloc] init];
        midnight.name = @"Midnight Slate (Dark)";
        midnight.navBarTopColor = JTRGB(58, 62, 70);
        midnight.navBarBottomColor = JTRGB(26, 28, 34);
        midnight.navBarTextColor = [UIColor whiteColor];
        midnight.tabBarTopColor = JTRGB(42, 44, 50);
        midnight.tabBarBottomColor = JTRGB(16, 17, 20);
        midnight.tabBarTintColor = JTRGB(100, 185, 255);
        midnight.backgroundColor = JTRGB(24, 26, 30);
        midnight.cellBackgroundColor = JTRGB(36, 39, 46);
        midnight.cellSeparatorColor = JTRGB(56, 60, 70);
        midnight.primaryTextColor = JTRGB(240, 244, 250);
        midnight.secondaryTextColor = JTRGB(156, 164, 178);
        midnight.accentColor = JTRGB(100, 185, 255);
        midnight.miniPlayerTopColor = JTRGB(48, 52, 60);
        midnight.miniPlayerBottomColor = JTRGB(22, 24, 28);
        midnight.isDarkTheme = YES;

        JTTheme *jellyfin = [[JTTheme alloc] init];
        jellyfin.name = @"Jellyfin Purple";
        jellyfin.navBarTopColor = JTRGB(148, 102, 214);
        jellyfin.navBarBottomColor = JTRGB(86, 44, 152);
        jellyfin.navBarTextColor = [UIColor whiteColor];
        jellyfin.tabBarTopColor = JTRGB(48, 36, 68);
        jellyfin.tabBarBottomColor = JTRGB(24, 16, 36);
        jellyfin.tabBarTintColor = JTRGB(188, 146, 255);
        jellyfin.backgroundColor = JTRGB(228, 224, 238);
        jellyfin.cellBackgroundColor = [UIColor whiteColor];
        jellyfin.cellSeparatorColor = JTRGB(210, 204, 222);
        jellyfin.primaryTextColor = JTRGB(32, 24, 48);
        jellyfin.secondaryTextColor = JTRGB(110, 100, 130);
        jellyfin.accentColor = JTRGB(110, 56, 188);
        jellyfin.miniPlayerTopColor = JTRGB(78, 52, 118);
        jellyfin.miniPlayerBottomColor = JTRGB(42, 26, 68);
        jellyfin.isDarkTheme = NO;

        JTTheme *linen = [[JTTheme alloc] init];
        linen.name = @"Warm Linen";
        linen.navBarTopColor = JTRGB(154, 122, 92);
        linen.navBarBottomColor = JTRGB(102, 74, 50);
        linen.navBarTextColor = [UIColor whiteColor];
        linen.tabBarTopColor = JTRGB(68, 52, 40);
        linen.tabBarBottomColor = JTRGB(34, 24, 18);
        linen.tabBarTintColor = JTRGB(245, 196, 120);
        linen.backgroundColor = JTRGB(236, 228, 216);
        linen.cellBackgroundColor = JTRGB(252, 249, 244);
        linen.cellSeparatorColor = JTRGB(216, 206, 192);
        linen.primaryTextColor = JTRGB(48, 36, 26);
        linen.secondaryTextColor = JTRGB(124, 108, 92);
        linen.accentColor = JTRGB(152, 92, 38);
        linen.miniPlayerTopColor = JTRGB(92, 72, 54);
        linen.miniPlayerBottomColor = JTRGB(52, 38, 28);
        linen.isDarkTheme = NO;

        themes = @[classicBlue, midnight, jellyfin, linen];
    });
    return themes;
}

+ (instancetype)currentTheme {
    NSArray *all = [self allThemes];
    NSInteger idx = [JTSettings sharedSettings].selectedThemeIndex;
    if (idx < 0 || idx >= (NSInteger)all.count) idx = 0;
    return all[idx];
}

@end
