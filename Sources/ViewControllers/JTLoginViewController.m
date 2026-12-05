#import "JTLoginViewController.h"
#import "JTJellyfinClient.h"
#import "JTSettings.h"
#import "JTTheme.h"
#import "JTUIHelpers.h"
#import <QuartzCore/QuartzCore.h>

@interface JTLoginViewController () <UITextFieldDelegate>
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, strong) UITextField *serverField;
@property (nonatomic, strong) UITextField *userField;
@property (nonatomic, strong) UITextField *passField;
@property (nonatomic, strong) UISwitch *tlsSwitch;
@property (nonatomic, strong) UIButton *loginButton;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@end

@implementation JTLoginViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"JellyTunes";
    [JTUIHelpers configureClassicViewController:self];
    [JTUIHelpers applyThemeToNavigationBar:self.navigationController.navigationBar];

    self.scrollView = [[UIScrollView alloc] initWithFrame:self.view.bounds];
    self.scrollView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.scrollView.alwaysBounceVertical = YES;
    [self.view addSubview:self.scrollView];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dismissKeyboard)];
    [self.scrollView addGestureRecognizer:tap];

    JTTheme *theme = [JTTheme currentTheme];

    UILabel *header = [[UILabel alloc] initWithFrame:CGRectZero];
    header.tag = 100;
    header.text = @"Connect to Jellyfin";
    header.font = [UIFont boldSystemFontOfSize:22.0];
    header.textAlignment = NSTextAlignmentCenter;
    header.textColor = theme.primaryTextColor;
    header.backgroundColor = [UIColor clearColor];
    [self.scrollView addSubview:header];

    UILabel *sub = [[UILabel alloc] initWithFrame:CGRectZero];
    sub.tag = 101;
    sub.text = @"Classic Music Player for iOS 7";
    sub.font = [UIFont systemFontOfSize:13.0];
    sub.textAlignment = NSTextAlignmentCenter;
    sub.textColor = theme.secondaryTextColor;
    sub.backgroundColor = [UIColor clearColor];
    [self.scrollView addSubview:sub];

    self.cardView = [[UIView alloc] initWithFrame:CGRectZero];
    self.cardView.backgroundColor = theme.cellBackgroundColor;
    self.cardView.layer.cornerRadius = 10.0;
    self.cardView.layer.borderWidth = 1.0;
    self.cardView.layer.borderColor = theme.cellSeparatorColor.CGColor;
    self.cardView.layer.masksToBounds = YES;
    [self.scrollView addSubview:self.cardView];

    self.serverField = [self makeFieldWithPlaceholder:@"https://jellyfin.example.com" secure:NO];
    self.serverField.keyboardType = UIKeyboardTypeURL;
    self.serverField.returnKeyType = UIReturnKeyNext;
    self.serverField.text = [JTSettings sharedSettings].serverURL;

    self.userField = [self makeFieldWithPlaceholder:@"Username" secure:NO];
    self.userField.returnKeyType = UIReturnKeyNext;
    self.userField.text = [JTSettings sharedSettings].username;

    self.passField = [self makeFieldWithPlaceholder:@"Password" secure:YES];
    self.passField.returnKeyType = UIReturnKeyGo;

    [self.cardView addSubview:self.serverField];
    [self.cardView addSubview:self.userField];
    [self.cardView addSubview:self.passField];

    for (NSInteger i = 0; i < 2; i++) {
        UIView *sep = [[UIView alloc] initWithFrame:CGRectZero];
        sep.tag = 200 + i;
        sep.backgroundColor = theme.cellSeparatorColor;
        [self.cardView addSubview:sep];
    }

    UIView *tlsRow = [[UIView alloc] initWithFrame:CGRectZero];
    tlsRow.tag = 300;
    tlsRow.backgroundColor = theme.cellBackgroundColor;
    tlsRow.layer.cornerRadius = 10.0;
    tlsRow.layer.borderWidth = 1.0;
    tlsRow.layer.borderColor = theme.cellSeparatorColor.CGColor;
    [self.scrollView addSubview:tlsRow];

    UILabel *tlsLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    tlsLabel.tag = 301;
    tlsLabel.text = @"Trust Outdated HTTPS Certs";
    tlsLabel.font = [UIFont systemFontOfSize:14.0];
    tlsLabel.adjustsFontSizeToFitWidth = YES;
    tlsLabel.textColor = theme.primaryTextColor;
    tlsLabel.backgroundColor = [UIColor clearColor];
    [tlsRow addSubview:tlsLabel];

    self.tlsSwitch = [[UISwitch alloc] init];
    self.tlsSwitch.on = [JTSettings sharedSettings].allowUntrustedHTTPS;
    self.tlsSwitch.onTintColor = theme.accentColor;
    [self.tlsSwitch addTarget:self action:@selector(tlsSwitchChanged:) forControlEvents:UIControlEventValueChanged];
    [tlsRow addSubview:self.tlsSwitch];

    self.loginButton = [JTUIHelpers makeGlossyButtonWithTitle:@"Sign In"
                                                     topColor:theme.navBarTopColor
                                                  bottomColor:theme.navBarBottomColor];
    [self.loginButton addTarget:self action:@selector(signInTapped:) forControlEvents:UIControlEventTouchUpInside];
    [self.scrollView addSubview:self.loginButton];

    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhite];
    self.spinner.hidesWhenStopped = YES;
    [self.loginButton addSubview:self.spinner];
}

- (UITextField *)makeFieldWithPlaceholder:(NSString *)placeholder secure:(BOOL)secure {
    JTTheme *theme = [JTTheme currentTheme];
    UITextField *tf = [[UITextField alloc] initWithFrame:CGRectZero];
    tf.placeholder = placeholder;
    tf.secureTextEntry = secure;
    tf.autocapitalizationType = UITextAutocapitalizationTypeNone;
    tf.autocorrectionType = UITextAutocorrectionTypeNo;
    tf.clearButtonMode = UITextFieldViewModeWhileEditing;
    tf.contentVerticalAlignment = UIControlContentVerticalAlignmentCenter;
    tf.font = [UIFont systemFontOfSize:16.0];
    tf.textColor = theme.primaryTextColor;
    tf.delegate = self;
    return tf;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat w = self.view.bounds.size.width;
    CGFloat maxCardW = [JTUIHelpers isIPad] ? 420.0 : (w - 32.0);
    CGFloat x = floor((w - maxCardW) / 2.0);
    CGFloat y = [JTUIHelpers isIPad] ? 48.0 : 20.0;

    UILabel *header = (UILabel *)[self.scrollView viewWithTag:100];
    header.frame = CGRectMake(x, y, maxCardW, 28.0);
    y += 30.0;

    UILabel *sub = (UILabel *)[self.scrollView viewWithTag:101];
    sub.frame = CGRectMake(x, y, maxCardW, 18.0);
    y += 28.0;

    CGFloat rowH = 44.0;
    self.cardView.frame = CGRectMake(x, y, maxCardW, rowH * 3);
    self.serverField.frame = CGRectMake(12, 0, maxCardW - 24, rowH);
    self.userField.frame   = CGRectMake(12, rowH, maxCardW - 24, rowH);
    self.passField.frame   = CGRectMake(12, rowH * 2, maxCardW - 24, rowH);

    [self.cardView viewWithTag:200].frame = CGRectMake(12, rowH, maxCardW - 12, 1.0);
    [self.cardView viewWithTag:201].frame = CGRectMake(12, rowH * 2, maxCardW - 12, 1.0);
    y += rowH * 3 + 14.0;

    UIView *tlsRow = [self.scrollView viewWithTag:300];
    tlsRow.frame = CGRectMake(x, y, maxCardW, 44.0);
    [self.tlsSwitch sizeToFit];
    CGSize swSize = self.tlsSwitch.frame.size;
    self.tlsSwitch.frame = CGRectMake(maxCardW - swSize.width - 10.0,
                                      floor((44.0 - swSize.height) / 2.0),
                                      swSize.width,
                                      swSize.height);
    UILabel *tlsLabel = (UILabel *)[tlsRow viewWithTag:301];
    tlsLabel.frame = CGRectMake(12.0, 0, CGRectGetMinX(self.tlsSwitch.frame) - 20.0, 44.0);
    y += 44.0 + 18.0;

    self.loginButton.frame = CGRectMake(x, y, maxCardW, 42.0);
    self.spinner.center = CGPointMake(maxCardW - 24.0, 21.0);
    y += 62.0;

    self.scrollView.contentSize = CGSizeMake(w, MAX(y, self.view.bounds.size.height + 1.0));
}

- (void)dismissKeyboard {
    [self.view endEditing:YES];
}

- (void)tlsSwitchChanged:(UISwitch *)sender {
    [JTSettings sharedSettings].allowUntrustedHTTPS = sender.isOn;
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    if (textField == self.serverField) {
        [self.userField becomeFirstResponder];
    } else if (textField == self.userField) {
        [self.passField becomeFirstResponder];
    } else {
        [self signInTapped:nil];
    }
    return YES;
}

- (void)signInTapped:(id)sender {
    [self dismissKeyboard];
    self.loginButton.enabled = NO;
    [self.spinner startAnimating];

    __weak typeof(self) weakSelf = self;
    [[JTJellyfinClient sharedClient] authenticateWithServerURL:self.serverField.text
                                                      username:self.userField.text
                                                      password:self.passField.text
                                                    completion:^(BOOL success, NSString *errorMessage) {
        weakSelf.loginButton.enabled = YES;
        [weakSelf.spinner stopAnimating];
        if (success) {
            if (weakSelf.onLoginSuccess) weakSelf.onLoginSuccess();
        } else {
            [JTUIHelpers showAlertWithTitle:@"Sign In Failed" message:errorMessage ?: @"Unable to connect."];
        }
    }];
}

@end
