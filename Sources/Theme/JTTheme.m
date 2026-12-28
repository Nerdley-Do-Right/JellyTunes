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

        JTTheme *oled = [[JTTheme alloc] init];
        oled.name = @"OLED Pitch Black";
        oled.navBarTopColor = JTRGB(34, 34, 38);
        oled.navBarBottomColor = JTRGB(10, 10, 12);
        oled.navBarTextColor = [UIColor whiteColor];
        oled.tabBarTopColor = JTRGB(26, 26, 28);
        oled.tabBarBottomColor = JTRGB(6, 6, 8);
        oled.tabBarTintColor = JTRGB(110, 210, 255);
        oled.backgroundColor = JTRGB(0, 0, 0);
        oled.cellBackgroundColor = JTRGB(16, 16, 18);
        oled.cellSeparatorColor = JTRGB(38, 38, 44);
        oled.primaryTextColor = JTRGB(245, 247, 250);
        oled.secondaryTextColor = JTRGB(145, 150, 160);
        oled.accentColor = JTRGB(110, 210, 255);
        oled.miniPlayerTopColor = JTRGB(30, 30, 34);
        oled.miniPlayerBottomColor = JTRGB(10, 10, 12);
        oled.isDarkTheme = YES;

        JTTheme *emerald = [[JTTheme alloc] init];
        emerald.name = @"Emerald Mint";
        emerald.navBarTopColor = JTRGB(76, 168, 122);
        emerald.navBarBottomColor = JTRGB(34, 112, 74);
        emerald.navBarTextColor = [UIColor whiteColor];
        emerald.tabBarTopColor = JTRGB(28, 54, 42);
        emerald.tabBarBottomColor = JTRGB(14, 28, 22);
        emerald.tabBarTintColor = JTRGB(120, 245, 180);
        emerald.backgroundColor = JTRGB(220, 234, 226);
        emerald.cellBackgroundColor = JTRGB(248, 252, 250);
        emerald.cellSeparatorColor = JTRGB(196, 216, 204);
        emerald.primaryTextColor = JTRGB(20, 42, 30);
        emerald.secondaryTextColor = JTRGB(92, 122, 106);
        emerald.accentColor = JTRGB(34, 126, 80);
        emerald.miniPlayerTopColor = JTRGB(42, 92, 66);
        emerald.miniPlayerBottomColor = JTRGB(22, 52, 36);
        emerald.isDarkTheme = NO;

        JTTheme *coral = [[JTTheme alloc] init];
        coral.name = @"Sunset Coral";
        coral.navBarTopColor = JTRGB(228, 112, 92);
        coral.navBarBottomColor = JTRGB(172, 62, 52);
        coral.navBarTextColor = [UIColor whiteColor];
        coral.tabBarTopColor = JTRGB(64, 34, 34);
        coral.tabBarBottomColor = JTRGB(32, 16, 18);
        coral.tabBarTintColor = JTRGB(255, 168, 132);
        coral.backgroundColor = JTRGB(240, 228, 224);
        coral.cellBackgroundColor = JTRGB(255, 250, 248);
        coral.cellSeparatorColor = JTRGB(224, 202, 198);
        coral.primaryTextColor = JTRGB(48, 26, 26);
        coral.secondaryTextColor = JTRGB(132, 98, 96);
        coral.accentColor = JTRGB(192, 68, 56);
        coral.miniPlayerTopColor = JTRGB(118, 48, 44);
        coral.miniPlayerBottomColor = JTRGB(68, 26, 24);
        coral.isDarkTheme = NO;

        JTTheme *nordic = [[JTTheme alloc] init];
        nordic.name = @"Nordic Ice";
        nordic.navBarTopColor = JTRGB(106, 134, 162);
        nordic.navBarBottomColor = JTRGB(58, 82, 108);
        nordic.navBarTextColor = [UIColor whiteColor];
        nordic.tabBarTopColor = JTRGB(42, 54, 68);
        nordic.tabBarBottomColor = JTRGB(22, 28, 36);
        nordic.tabBarTintColor = JTRGB(152, 214, 248);
        nordic.backgroundColor = JTRGB(226, 234, 242);
        nordic.cellBackgroundColor = JTRGB(248, 251, 255);
        nordic.cellSeparatorColor = JTRGB(204, 214, 226);
        nordic.primaryTextColor = JTRGB(28, 38, 52);
        nordic.secondaryTextColor = JTRGB(104, 118, 136);
        nordic.accentColor = JTRGB(56, 108, 158);
        nordic.miniPlayerTopColor = JTRGB(64, 84, 106);
        nordic.miniPlayerBottomColor = JTRGB(36, 48, 64);
        nordic.isDarkTheme = NO;

        JTTheme *rose = [[JTTheme alloc] init];
        rose.name = @"Rose Gold";
        rose.navBarTopColor = JTRGB(196, 134, 146);
        rose.navBarBottomColor = JTRGB(144, 82, 96);
        rose.navBarTextColor = [UIColor whiteColor];
        rose.tabBarTopColor = JTRGB(62, 40, 46);
        rose.tabBarBottomColor = JTRGB(32, 20, 24);
        rose.tabBarTintColor = JTRGB(248, 190, 202);
        rose.backgroundColor = JTRGB(242, 232, 234);
        rose.cellBackgroundColor = JTRGB(254, 249, 250);
        rose.cellSeparatorColor = JTRGB(224, 206, 210);
        rose.primaryTextColor = JTRGB(52, 30, 36);
        rose.secondaryTextColor = JTRGB(132, 102, 110);
        rose.accentColor = JTRGB(162, 82, 98);
        rose.miniPlayerTopColor = JTRGB(106, 58, 68);
        rose.miniPlayerBottomColor = JTRGB(62, 32, 38);
        rose.isDarkTheme = NO;

        JTTheme *amber = [[JTTheme alloc] init];
        amber.name = @"Terminal Amber";
        amber.navBarTopColor = JTRGB(52, 42, 24);
        amber.navBarBottomColor = JTRGB(26, 20, 12);
        amber.navBarTextColor = JTRGB(255, 192, 64);
        amber.tabBarTopColor = JTRGB(34, 28, 18);
        amber.tabBarBottomColor = JTRGB(16, 13, 8);
        amber.tabBarTintColor = JTRGB(255, 192, 64);
        amber.backgroundColor = JTRGB(18, 16, 12);
        amber.cellBackgroundColor = JTRGB(28, 24, 18);
        amber.cellSeparatorColor = JTRGB(64, 52, 32);
        amber.primaryTextColor = JTRGB(255, 204, 92);
        amber.secondaryTextColor = JTRGB(186, 142, 64);
        amber.accentColor = JTRGB(255, 192, 64);
        amber.miniPlayerTopColor = JTRGB(48, 38, 22);
        amber.miniPlayerBottomColor = JTRGB(24, 18, 10);
        amber.isDarkTheme = YES;

        JTTheme *radiance = [[JTTheme alloc] init];
        radiance.name = @"Radiance";
        radiance.navBarTopColor = JTRGB(184, 29, 78);
        radiance.navBarBottomColor = JTRGB(102, 16, 44);
        radiance.navBarTextColor = [UIColor whiteColor];
        radiance.tabBarTopColor = JTRGB(26, 30, 42);
        radiance.tabBarBottomColor = JTRGB(12, 14, 20);
        radiance.tabBarTintColor = JTRGB(126, 232, 250);
        radiance.backgroundColor = JTRGB(13, 14, 20);
        radiance.cellBackgroundColor = JTRGB(22, 24, 34);
        radiance.cellSeparatorColor = JTRGB(42, 46, 63);
        radiance.primaryTextColor = JTRGB(245, 247, 255);
        radiance.secondaryTextColor = JTRGB(168, 178, 204);
        radiance.accentColor = JTRGB(255, 82, 119);
        radiance.miniPlayerTopColor = JTRGB(34, 36, 52);
        radiance.miniPlayerBottomColor = JTRGB(16, 18, 26);
        radiance.isDarkTheme = YES;
        radiance.isRainbowTheme = YES;

        themes = @[classicBlue, midnight, jellyfin, linen, oled, emerald, coral, nordic, rose, amber, radiance];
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
