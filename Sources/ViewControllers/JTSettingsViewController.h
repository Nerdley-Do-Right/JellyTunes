#import <UIKit/UIKit.h>

@interface JTSettingsViewController : UITableViewController

@property (nonatomic, copy) void (^onLogout)(void);

@end
