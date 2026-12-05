#import <UIKit/UIKit.h>

@interface JTLoginViewController : UIViewController

@property (nonatomic, copy) void (^onLoginSuccess)(void);

@end
