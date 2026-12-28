#import "JTAppDelegate.h"
#import "JTSettings.h"
#import "JTJellyfinClient.h"
#import "JTAudioPlayer.h"
#import "JTTheme.h"
#import "JTUIHelpers.h"
#import "JTLoginViewController.h"
#import "JTMusicLibraryViewController.h"
#import "JTPlaylistsViewController.h"
#import "JTDownloadsViewController.h"
#import "JTSettingsViewController.h"
#import "JTMiniPlayerBar.h"
#import "JTNowPlayingViewController.h"

@interface JTMainTabBarController : UITabBarController
@property (nonatomic, strong) JTMiniPlayerBar *miniPlayer;
@end

@implementation JTMainTabBarController

- (void)viewDidLoad {
    [super viewDidLoad];
    [JTUIHelpers applyThemeToTabBar:self.tabBar];

    self.miniPlayer = [[JTMiniPlayerBar alloc] initWithFrame:CGRectZero];

    __weak typeof(self) weakSelf = self;
    self.miniPlayer.onTapBar = ^{
        JTNowPlayingViewController *np = [[JTNowPlayingViewController alloc] init];
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:np];
        if ([JTUIHelpers isIPad]) {
            nav.modalPresentationStyle = UIModalPresentationFormSheet;
        }
        [weakSelf presentViewController:nav animated:YES completion:nil];
    };
    [self.view addSubview:self.miniPlayer];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(layoutMiniPlayer)
                                                 name:JTAudioPlayerStateDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(applyTheme)
                                                 name:JTThemeDidChangeNotification
                                               object:nil];
}

- (void)dealloc {

    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)applyTheme {
    [JTUIHelpers applyThemeToTabBar:self.tabBar];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self layoutMiniPlayer];
}

- (void)layoutMiniPlayer {
    CGFloat barH = 50.0;
    CGFloat tabH = self.tabBar.frame.size.height;
    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;

    self.miniPlayer.frame = CGRectMake(0, h - tabH - barH, w, barH);
    BOOL visible = ([JTAudioPlayer sharedPlayer].currentTrack != nil);
    self.miniPlayer.hidden = !visible;

    // Adjust table insets for mini-player
    CGFloat extraBottom = visible ? barH : 0.0;
    for (UIViewController *vc in self.viewControllers) {
        UIViewController *top = vc;
        if ([vc isKindOfClass:[UINavigationController class]]) {
            top = ((UINavigationController *)vc).topViewController;
        }
        if ([top isKindOfClass:[UITableViewController class]]) {
            UITableView *tv = ((UITableViewController *)top).tableView;
            UIEdgeInsets insets = tv.contentInset;
            insets.bottom = extraBottom;
            tv.contentInset = insets;
            tv.scrollIndicatorInsets = insets;
        }
    }
}

@end

#pragma mark - JTAppDelegate

@implementation JTAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];

    [[UIApplication sharedApplication] beginReceivingRemoteControlEvents];
    [self becomeFirstResponder];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleSessionExpired)
                                                 name:JTAuthSessionExpiredNotification
                                               object:nil];

    if ([[JTSettings sharedSettings] isLoggedIn]) {
        [self showMainInterface];
    } else {
        [self showLoginInterface];
    }

    [self.window makeKeyAndVisible];
    return YES;
}

- (BOOL)canBecomeFirstResponder {
    return YES;
}

- (void)remoteControlReceivedWithEvent:(UIEvent *)event {
    [[JTAudioPlayer sharedPlayer] handleRemoteControlEvent:event];
}

- (void)handleSessionExpired {
    UINavigationController *nav = (UINavigationController *)self.window.rootViewController;
    if ([nav isKindOfClass:[UINavigationController class]] &&
        [nav.topViewController isKindOfClass:[JTLoginViewController class]]) {
        return;
    }
    [self showLoginInterface];
    [JTUIHelpers showAlertWithTitle:@"Session Expired"
                            message:@"Your Jellyfin session expired (HTTP 401). Please sign in again."];
}

- (void)showLoginInterface {
    JTLoginViewController *login = [[JTLoginViewController alloc] init];
    __weak typeof(self) weakSelf = self;
    login.onLoginSuccess = ^{
        [weakSelf showMainInterface];
    };
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:login];
    self.window.rootViewController = nav;
}

- (void)showMainInterface {
    JTMusicLibraryViewController *music = [[JTMusicLibraryViewController alloc] initWithStyle:UITableViewStylePlain];
    UINavigationController *musicNav = [[UINavigationController alloc] initWithRootViewController:music];
    musicNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Music" image:[JTUIHelpers tabBarIconNamed:@"music"] tag:0];

    JTPlaylistsViewController *playlists = [[JTPlaylistsViewController alloc] initWithStyle:UITableViewStylePlain];
    UINavigationController *plNav = [[UINavigationController alloc] initWithRootViewController:playlists];
    plNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Playlists" image:[JTUIHelpers tabBarIconNamed:@"playlists"] tag:1];

    JTDownloadsViewController *downloads = [[JTDownloadsViewController alloc] initWithStyle:UITableViewStylePlain];
    UINavigationController *dlNav = [[UINavigationController alloc] initWithRootViewController:downloads];
    dlNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Downloads" image:[JTUIHelpers tabBarIconNamed:@"downloads"] tag:2];

    JTSettingsViewController *settings = [[JTSettingsViewController alloc] init];
    __weak typeof(self) weakSelf = self;
    settings.onLogout = ^{
        [weakSelf showLoginInterface];
    };
    UINavigationController *setNav = [[UINavigationController alloc] initWithRootViewController:settings];
    setNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Settings" image:[JTUIHelpers tabBarIconNamed:@"settings"] tag:3];

    JTMainTabBarController *tabs = [[JTMainTabBarController alloc] init];
    tabs.viewControllers = @[musicNav, plNav, dlNav, setNav];
    self.window.rootViewController = tabs;
}

@end
