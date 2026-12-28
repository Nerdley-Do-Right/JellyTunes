#import "JTUIHelpers.h"
#import <QuartzCore/QuartzCore.h>

@implementation JTUIHelpers

+ (BOOL)isIPad {
    return (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad);
}

+ (void)configureClassicViewController:(UIViewController *)vc {
    if (!vc) return;
    vc.view.backgroundColor = [JTTheme currentTheme].backgroundColor;
}

+ (UIImage *)glossyBarImageWithTopColor:(UIColor *)topColor
                            bottomColor:(UIColor *)bottomColor
                                 height:(CGFloat)height {
    CGSize size = CGSizeMake(2.0, height);
    UIGraphicsBeginImageContextWithOptions(size, YES, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    NSArray *colors = @[(__bridge id)topColor.CGColor, (__bridge id)bottomColor.CGColor];
    CGFloat locations[] = {0.0, 1.0};
    CGGradientRef gradient = CGGradientCreateWithColors(space, (__bridge CFArrayRef)colors, locations);

    CGContextDrawLinearGradient(ctx, gradient, CGPointMake(0, 0), CGPointMake(0, height), 0);

    CGContextSetFillColorWithColor(ctx, [UIColor colorWithWhite:1.0 alpha:0.16].CGColor);
    CGContextFillRect(ctx, CGRectMake(0, 0, size.width, height * 0.48));

    CGContextSetFillColorWithColor(ctx, [UIColor colorWithWhite:1.0 alpha:0.35].CGColor);
    CGContextFillRect(ctx, CGRectMake(0, 0, size.width, 1.0));

    CGContextSetFillColorWithColor(ctx, [UIColor colorWithWhite:0.0 alpha:0.35].CGColor);
    CGContextFillRect(ctx, CGRectMake(0, height - 1.0, size.width, 1.0));

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    CGGradientRelease(gradient);
    CGColorSpaceRelease(space);
    UIGraphicsEndImageContext();

    return [img resizableImageWithCapInsets:UIEdgeInsetsMake(2, 0, 2, 0)];
}

+ (UIImage *)glossyRainbowBarImageWithHeight:(CGFloat)height darkOverlay:(CGFloat)darkOverlay {
    CGSize size = CGSizeMake(320.0, height);
    UIGraphicsBeginImageContextWithOptions(size, YES, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();

    NSArray *colors = @[
        (__bridge id)[UIColor colorWithRed:0.68 green:0.09 blue:0.24 alpha:1.0].CGColor,
        (__bridge id)[UIColor colorWithRed:0.74 green:0.32 blue:0.08 alpha:1.0].CGColor,
        (__bridge id)[UIColor colorWithRed:0.07 green:0.52 blue:0.32 alpha:1.0].CGColor,
        (__bridge id)[UIColor colorWithRed:0.10 green:0.32 blue:0.72 alpha:1.0].CGColor,
        (__bridge id)[UIColor colorWithRed:0.46 green:0.13 blue:0.66 alpha:1.0].CGColor
    ];
    CGFloat locations[] = {0.0, 0.24, 0.50, 0.76, 1.0};
    CGGradientRef rainbow = CGGradientCreateWithColors(space, (__bridge CFArrayRef)colors, locations);
    CGContextDrawLinearGradient(ctx, rainbow, CGPointMake(0, 0), CGPointMake(size.width, 0), 0);
    CGGradientRelease(rainbow);

    NSArray *shade = @[
        (__bridge id)[UIColor colorWithWhite:0.0 alpha:darkOverlay * 0.55].CGColor,
        (__bridge id)[UIColor colorWithWhite:0.0 alpha:darkOverlay].CGColor
    ];
    CGFloat shadeLocs[] = {0.0, 1.0};
    CGGradientRef shadeGrad = CGGradientCreateWithColors(space, (__bridge CFArrayRef)shade, shadeLocs);
    CGContextDrawLinearGradient(ctx, shadeGrad, CGPointMake(0, 0), CGPointMake(0, height), 0);
    CGGradientRelease(shadeGrad);

    CGContextSetFillColorWithColor(ctx, [UIColor colorWithWhite:1.0 alpha:0.14].CGColor);
    CGContextFillRect(ctx, CGRectMake(0, 0, size.width, height * 0.46));

    CGContextSetFillColorWithColor(ctx, [UIColor colorWithWhite:1.0 alpha:0.28].CGColor);
    CGContextFillRect(ctx, CGRectMake(0, 0, size.width, 1.0));

    CGContextSetFillColorWithColor(ctx, [UIColor colorWithWhite:0.0 alpha:0.45].CGColor);
    CGContextFillRect(ctx, CGRectMake(0, height - 1.0, size.width, 1.0));

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    CGColorSpaceRelease(space);
    UIGraphicsEndImageContext();
    return [img resizableImageWithCapInsets:UIEdgeInsetsMake(2, 0, 2, 0)];
}

+ (void)applyThemeToNavigationBar:(UINavigationBar *)navBar {
    if (!navBar) return;
    JTTheme *theme = [JTTheme currentTheme];
    navBar.tintColor = theme.navBarBottomColor;

    UIImage *bg = theme.isRainbowTheme
        ? [self glossyRainbowBarImageWithHeight:44.0 darkOverlay:0.28]
        : [self glossyBarImageWithTopColor:theme.navBarTopColor bottomColor:theme.navBarBottomColor height:44.0];
    [navBar setBackgroundImage:bg forBarMetrics:UIBarMetricsDefault];

    navBar.titleTextAttributes = @{
        UITextAttributeTextColor: theme.navBarTextColor,
        UITextAttributeTextShadowColor: [UIColor colorWithWhite:0.0 alpha:0.65],
        UITextAttributeTextShadowOffset: [NSValue valueWithUIOffset:UIOffsetMake(0, -1)],
        UITextAttributeFont: [UIFont boldSystemFontOfSize:18.0]
    };
}

+ (void)applyThemeToTabBar:(UITabBar *)tabBar {
    if (!tabBar) return;
    JTTheme *theme = [JTTheme currentTheme];
    tabBar.selectedImageTintColor = theme.tabBarTintColor;

    UIImage *bg = theme.isRainbowTheme
        ? [self glossyRainbowBarImageWithHeight:49.0 darkOverlay:0.52]
        : [self glossyBarImageWithTopColor:theme.tabBarTopColor bottomColor:theme.tabBarBottomColor height:49.0];
    [tabBar setBackgroundImage:bg];
}

+ (void)applyThemeToTableView:(UITableView *)tableView {
    if (!tableView) return;
    JTTheme *theme = [JTTheme currentTheme];
    tableView.backgroundColor = theme.backgroundColor;
    tableView.backgroundView = nil;
    tableView.separatorColor = theme.cellSeparatorColor;
}

+ (void)styleCell:(UITableViewCell *)cell {
    [self styleCell:cell enabled:YES];
}

+ (void)styleCell:(UITableViewCell *)cell enabled:(BOOL)enabled {
    if (!cell) return;
    JTTheme *theme = [JTTheme currentTheme];
    cell.backgroundColor = theme.cellBackgroundColor;
    cell.contentView.backgroundColor = [UIColor clearColor];
    cell.textLabel.backgroundColor = [UIColor clearColor];
    cell.detailTextLabel.backgroundColor = [UIColor clearColor];
    if (enabled) {
        cell.textLabel.textColor = theme.primaryTextColor;
        cell.detailTextLabel.textColor = theme.secondaryTextColor;
        cell.textLabel.alpha = 1.0;
        cell.detailTextLabel.alpha = 1.0;
        cell.imageView.alpha = 1.0;
        cell.selectionStyle = UITableViewCellSelectionStyleBlue;
    } else {
        cell.textLabel.textColor = [UIColor grayColor];
        cell.detailTextLabel.textColor = [UIColor lightGrayColor];
        cell.textLabel.alpha = 0.55;
        cell.detailTextLabel.alpha = 0.55;
        cell.imageView.alpha = 0.4;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }
}

+ (UIView *)headerViewWithTitle:(NSString *)title forTableView:(UITableView *)tableView {
    if (title.length == 0) return nil;
    JTTheme *theme = [JTTheme currentTheme];
    CGFloat w = tableView.bounds.size.width > 0 ? tableView.bounds.size.width : 320.0;
    UIView *container = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 30.0)];
    container.backgroundColor = [UIColor clearColor];

    CGFloat xPad = (tableView.style == UITableViewStyleGrouped) ? 18.0 : 12.0;
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(xPad, 6.0, w - xPad * 2, 20.0)];
    label.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    label.text = title;
    label.font = [UIFont boldSystemFontOfSize:14.0];
    label.backgroundColor = [UIColor clearColor];
    label.textColor = theme.isDarkTheme ? theme.primaryTextColor : theme.secondaryTextColor;
    if (!theme.isDarkTheme) {
        label.shadowColor = [UIColor colorWithWhite:1.0 alpha:0.7];
        label.shadowOffset = CGSizeMake(0, 1);
    }
    [container addSubview:label];
    return container;
}

+ (UIButton *)makeGlossyButtonWithTitle:(NSString *)title
                               topColor:(UIColor *)topColor
                            bottomColor:(UIColor *)bottomColor {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
    [btn setTitle:title forState:UIControlStateNormal];
    [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont boldSystemFontOfSize:15.0];
    btn.titleLabel.shadowColor = [UIColor colorWithWhite:0.0 alpha:0.45];
    btn.titleLabel.shadowOffset = CGSizeMake(0, -1);

    UIImage *bg = [self glossyBarImageWithTopColor:topColor bottomColor:bottomColor height:40.0];
    [btn setBackgroundImage:bg forState:UIControlStateNormal];

    btn.layer.cornerRadius = 7.0;
    btn.layer.masksToBounds = YES;
    btn.layer.borderColor = [UIColor colorWithWhite:0.0 alpha:0.35].CGColor;
    btn.layer.borderWidth = 1.0;
    return btn;
}

+ (void)showAlertWithTitle:(NSString *)title message:(NSString *)message {
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:title
                                                    message:message
                                                   delegate:nil
                                          cancelButtonTitle:@"OK"
                                          otherButtonTitles:nil];
    [alert show];
}

+ (UIImage *)tabBarIconNamed:(NSString *)name {
    CGSize size = CGSizeMake(26.0, 26.0);
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [[UIColor whiteColor] setFill];
    [[UIColor whiteColor] setStroke];
    CGContextSetLineWidth(ctx, 2.0);

    if ([name isEqualToString:@"music"]) {
        CGContextFillEllipseInRect(ctx, CGRectMake(4, 16, 7, 5));
        CGContextFillEllipseInRect(ctx, CGRectMake(15, 14, 7, 5));
        CGContextMoveToPoint(ctx, 10, 18);
        CGContextAddLineToPoint(ctx, 10, 6);
        CGContextAddLineToPoint(ctx, 21, 4);
        CGContextAddLineToPoint(ctx, 21, 16);
        CGContextStrokePath(ctx);
    } else if ([name isEqualToString:@"playlists"]) {
        for (int i = 0; i < 3; i++) {
            CGFloat y = 6.0 + i * 6.0;
            CGContextFillRect(ctx, CGRectMake(4, y, 3, 3));
            CGContextFillRect(ctx, CGRectMake(9, y + 0.5, 13, 2));
        }
    } else if ([name isEqualToString:@"downloads"]) {
        CGContextMoveToPoint(ctx, 13, 4);
        CGContextAddLineToPoint(ctx, 13, 16);
        CGContextMoveToPoint(ctx, 8, 11);
        CGContextAddLineToPoint(ctx, 13, 16);
        CGContextAddLineToPoint(ctx, 18, 11);
        CGContextMoveToPoint(ctx, 5, 18);
        CGContextAddLineToPoint(ctx, 5, 21);
        CGContextAddLineToPoint(ctx, 21, 21);
        CGContextAddLineToPoint(ctx, 21, 18);
        CGContextStrokePath(ctx);
    } else if ([name isEqualToString:@"settings"]) {
        CGContextStrokeEllipseInRect(ctx, CGRectMake(5, 5, 16, 16));
        CGContextFillEllipseInRect(ctx, CGRectMake(10, 10, 6, 6));
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)playerIconNamed:(NSString *)name color:(UIColor *)color {
    CGSize size = CGSizeMake(22.0, 22.0);
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [(color ?: [UIColor whiteColor]) setFill];

    if ([name isEqualToString:@"play"]) {
        CGContextMoveToPoint(ctx, 5, 3);
        CGContextAddLineToPoint(ctx, 19, 11);
        CGContextAddLineToPoint(ctx, 5, 19);
        CGContextClosePath(ctx);
        CGContextFillPath(ctx);
    } else if ([name isEqualToString:@"pause"]) {
        CGContextFillRect(ctx, CGRectMake(5, 4, 4, 14));
        CGContextFillRect(ctx, CGRectMake(13, 4, 4, 14));
    } else if ([name isEqualToString:@"next"]) {
        CGContextMoveToPoint(ctx, 3, 4);
        CGContextAddLineToPoint(ctx, 11, 11);
        CGContextAddLineToPoint(ctx, 3, 18);
        CGContextClosePath(ctx);
        CGContextFillPath(ctx);

        CGContextMoveToPoint(ctx, 11, 4);
        CGContextAddLineToPoint(ctx, 19, 11);
        CGContextAddLineToPoint(ctx, 11, 18);
        CGContextClosePath(ctx);
        CGContextFillPath(ctx);
    } else if ([name isEqualToString:@"prev"]) {
        CGContextMoveToPoint(ctx, 19, 4);
        CGContextAddLineToPoint(ctx, 11, 11);
        CGContextAddLineToPoint(ctx, 19, 18);
        CGContextClosePath(ctx);
        CGContextFillPath(ctx);

        CGContextMoveToPoint(ctx, 11, 4);
        CGContextAddLineToPoint(ctx, 3, 11);
        CGContextAddLineToPoint(ctx, 11, 18);
        CGContextClosePath(ctx);
        CGContextFillPath(ctx);
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@end
