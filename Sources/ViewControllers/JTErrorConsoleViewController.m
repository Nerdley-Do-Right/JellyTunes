#import "JTErrorConsoleViewController.h"
#import "JTLogger.h"
#import "JTTheme.h"
#import "JTUIHelpers.h"

@interface JTErrorConsoleViewController ()
@property (nonatomic, strong) UITextView *textView;
@end

@implementation JTErrorConsoleViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Error Console";
    [JTUIHelpers configureClassicViewController:self];
    [JTUIHelpers applyThemeToNavigationBar:self.navigationController.navigationBar];

    UIBarButtonItem *clearBtn = [[UIBarButtonItem alloc] initWithTitle:@"Clear"
                                                                 style:UIBarButtonItemStyleBordered
                                                                target:self
                                                                action:@selector(clearTapped)];
    UIBarButtonItem *copyBtn = [[UIBarButtonItem alloc] initWithTitle:@"Copy"
                                                                style:UIBarButtonItemStyleBordered
                                                               target:self
                                                               action:@selector(copyTapped)];
    self.navigationItem.rightBarButtonItems = @[clearBtn, copyBtn];

    JTTheme *theme = [JTTheme currentTheme];
    self.textView = [[UITextView alloc] initWithFrame:self.view.bounds];
    self.textView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.textView.editable = NO;
    self.textView.font = [UIFont fontWithName:@"Courier" size:12.0] ?: [UIFont systemFontOfSize:12.0];
    self.textView.backgroundColor = theme.isDarkTheme ? [UIColor blackColor] : [UIColor colorWithWhite:0.12 alpha:1.0];
    self.textView.textColor = [UIColor colorWithRed:0.75 green:0.95 blue:0.75 alpha:1.0];
    [self.view addSubview:self.textView];

    [self reloadLog];
}

- (void)reloadLog {
    self.textView.text = [[JTLogger sharedLogger] readLogContents];
    if (self.textView.text.length > 0) {
        [self.textView scrollRangeToVisible:NSMakeRange(self.textView.text.length - 1, 1)];
    }
}

- (void)clearTapped {
    [[JTLogger sharedLogger] clearLog];
    [self reloadLog];
}

- (void)copyTapped {
    [UIPasteboard generalPasteboard].string = self.textView.text ?: @"";
    [JTUIHelpers showAlertWithTitle:@"Copied" message:@"Error log copied to clipboard."];
}

@end
