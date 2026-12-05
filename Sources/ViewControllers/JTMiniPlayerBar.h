#import <UIKit/UIKit.h>

@interface JTMiniPlayerBar : UIView

@property (nonatomic, copy) void (^onTapBar)(void);

- (void)refreshFromPlayer;
- (void)applyTheme;

@end
