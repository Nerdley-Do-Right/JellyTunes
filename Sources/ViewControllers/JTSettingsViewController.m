#import "JTSettingsViewController.h"
#import "JTErrorConsoleViewController.h"
#import "JTSettings.h"
#import "JTJellyfinClient.h"
#import "JTImageCache.h"
#import "JTDownloadManager.h"
#import "JTAudioPlayer.h"
#import "JTLogger.h"
#import "JTTheme.h"
#import "JTUIHelpers.h"

typedef NS_ENUM(NSInteger, JTSettingsSection) {
    JTSettingsSectionAccount = 0,
    JTSettingsSectionStreaming,
    JTSettingsSectionAppearance,
    JTSettingsSectionOffline,
    JTSettingsSectionStorage,
    JTSettingsSectionSecurity,
    JTSettingsSectionAbout,
    JTSettingsSectionCount
};

@interface JTSettingsViewController () <UIActionSheetDelegate>
@end

@implementation JTSettingsViewController

- (instancetype)init {
    return [super initWithStyle:UITableViewStyleGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Settings";
    [JTUIHelpers configureClassicViewController:self];
    [JTUIHelpers applyThemeToNavigationBar:self.navigationController.navigationBar];
    [JTUIHelpers applyThemeToTableView:self.tableView];
    [self setupFooter];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:JTThemeDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self.tableView selector:@selector(reloadData) name:JTDownloadsDidUpdateNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self.tableView selector:@selector(reloadData) name:JTSettingsDidChangeNotification object:nil];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.tableView reloadData];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [[NSNotificationCenter defaultCenter] removeObserver:self.tableView];
}

- (void)setupFooter {
    JTTheme *theme = [JTTheme currentTheme];
    UIView *footer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 44.0)];
    footer.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    footer.backgroundColor = [UIColor clearColor];

    UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(12, 6, footer.bounds.size.width - 24, 30.0)];
    label.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    label.text = @"Made with love by Programmer Extraordinaire";
    label.font = [UIFont systemFontOfSize:12.0];
    label.textAlignment = NSTextAlignmentCenter;
    label.textColor = theme.secondaryTextColor;
    label.backgroundColor = [UIColor clearColor];
    [footer addSubview:label];

    self.tableView.tableFooterView = footer;
}

- (void)applyTheme {
    [JTUIHelpers configureClassicViewController:self];
    [JTUIHelpers applyThemeToNavigationBar:self.navigationController.navigationBar];
    [JTUIHelpers applyThemeToTableView:self.tableView];
    [self setupFooter];
    [self.tableView reloadData];
}

- (NSString *)formattedDeviceFreeSpace {
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfFileSystemForPath:paths.lastObject error:nil];
    unsigned long long freeBytes = [attrs[NSFileSystemFreeSize] unsignedLongLongValue];
    double gb = freeBytes / (1024.0 * 1024.0 * 1024.0);
    return [NSString stringWithFormat:@"%.2f GB", gb];
}

#pragma mark - TableView DataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return JTSettingsSectionCount;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (section) {
        case JTSettingsSectionAccount:    return @"Account & Server";
        case JTSettingsSectionStreaming:  return @"Audio & Streaming";
        case JTSettingsSectionAppearance: return @"Album Art & Theme";
        case JTSettingsSectionOffline:    return @"Offline Mode";
        case JTSettingsSectionStorage:    return @"Storage Management";
        case JTSettingsSectionSecurity:   return @"Network & Diagnostics";
        case JTSettingsSectionAbout:      return @"About JellyTunes";
    }
    return nil;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    return 30.0;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    NSString *title = [self tableView:tableView titleForHeaderInSection:section];
    return [JTUIHelpers headerViewWithTitle:title forTableView:tableView];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    switch (section) {
        case JTSettingsSectionAccount:    return 3;
        case JTSettingsSectionStreaming:  return 3;
        case JTSettingsSectionAppearance: return 2;
        case JTSettingsSectionOffline:    return 2;
        case JTSettingsSectionStorage:    return 4;
        case JTSettingsSectionSecurity:   return 2;
        case JTSettingsSectionAbout:      return 2;
    }
    return 0;
}

- (UISwitch *)switchWithValue:(BOOL)on tag:(NSInteger)tag {
    UISwitch *sw = [[UISwitch alloc] init];
    sw.on = on;
    sw.tag = tag;
    sw.onTintColor = [JTTheme currentTheme].accentColor;
    [sw addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
    return sw;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cid = @"SettingsCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:cid];
    }
    [JTUIHelpers styleCell:cell];
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.selectionStyle = UITableViewCellSelectionStyleBlue;

    JTSettings *s = [JTSettings sharedSettings];
    JTTheme *theme = [JTTheme currentTheme];

    switch (indexPath.section) {
        case JTSettingsSectionAccount: {
            if (indexPath.row == 0) {
                cell.textLabel.text = @"Server";
                cell.detailTextLabel.text = s.serverURL ?: @"Not set";
                cell.selectionStyle = UITableViewCellSelectionStyleNone;
            } else if (indexPath.row == 1) {
                cell.textLabel.text = @"User";
                cell.detailTextLabel.text = s.username ?: @"Unknown";
                cell.selectionStyle = UITableViewCellSelectionStyleNone;
            } else {
                cell.textLabel.text = @"Sign Out";
                cell.textLabel.textColor = [UIColor colorWithRed:0.85 green:0.20 blue:0.20 alpha:1.0];
                cell.detailTextLabel.text = @"";
            }
            break;
        }
        case JTSettingsSectionStreaming: {
            if (indexPath.row == 0) {
                cell.textLabel.text = @"Playback Mode";
                cell.detailTextLabel.text = [s streamingModeDescription];
                cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            } else if (indexPath.row == 1) {
                cell.textLabel.text = @"Transcode Codec";
                cell.detailTextLabel.text = [s.transcodeCodec uppercaseString];
                cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            } else {
                cell.textLabel.text = @"Max Bitrate";
                cell.detailTextLabel.text = [NSString stringWithFormat:@"%ld kbps", (long)(s.transcodeBitrate / 1000)];
                cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            }
            break;
        }
        case JTSettingsSectionAppearance: {
            if (indexPath.row == 0) {
                cell.textLabel.text = @"Show Album Art";
                cell.detailTextLabel.text = @"";
                cell.selectionStyle = UITableViewCellSelectionStyleNone;
                cell.accessoryView = [self switchWithValue:s.showAlbumArt tag:100];
            } else {
                cell.textLabel.text = @"Theme";
                cell.detailTextLabel.text = theme.name;
                cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            }
            break;
        }
        case JTSettingsSectionOffline: {
            if (indexPath.row == 0) {
                cell.textLabel.text = @"Offline Mode";
                cell.detailTextLabel.text = @"";
                cell.selectionStyle = UITableViewCellSelectionStyleNone;
                cell.accessoryView = [self switchWithValue:s.offlineMode tag:101];
            } else {
                cell.textLabel.text = @"Prefer Downloaded Files";
                cell.detailTextLabel.text = @"";
                cell.selectionStyle = UITableViewCellSelectionStyleNone;
                cell.accessoryView = [self switchWithValue:s.preferDownloadedFiles tag:102];
            }
            break;
        }
        case JTSettingsSectionStorage: {
            if (indexPath.row == 0) {
                NSUInteger count = [JTDownloadManager sharedManager].downloadedTracks.count;
                cell.textLabel.text = @"Delete Offline Music";
                cell.textLabel.textColor = [UIColor colorWithRed:0.85 green:0.20 blue:0.20 alpha:1.0];
                cell.detailTextLabel.text = [NSString stringWithFormat:@"%lu (%@)", (unsigned long)count, [[JTDownloadManager sharedManager] formattedTotalDownloadsSize]];
            } else if (indexPath.row == 1) {
                cell.textLabel.text = @"Clear Artwork Cache";
                cell.detailTextLabel.text = [[JTImageCache sharedCache] formattedDiskCacheSize];
            } else if (indexPath.row == 2) {
                cell.textLabel.text = @"Clear Playlist Cache";
                cell.detailTextLabel.text = [[JTJellyfinClient sharedClient] formattedMetadataCacheSize];
            } else {
                cell.textLabel.text = @"Device Free Space";
                cell.detailTextLabel.text = [self formattedDeviceFreeSpace];
                cell.selectionStyle = UITableViewCellSelectionStyleNone;
            }
            break;
        }
        case JTSettingsSectionSecurity: {
            if (indexPath.row == 0) {
                cell.textLabel.text = @"Trust Outdated HTTPS Certs";
                cell.detailTextLabel.text = @"";
                cell.selectionStyle = UITableViewCellSelectionStyleNone;
                cell.accessoryView = [self switchWithValue:s.allowUntrustedHTTPS tag:103];
            } else {
                cell.textLabel.text = @"Error Console";
                cell.detailTextLabel.text = [[JTLogger sharedLogger] formattedLogFileSize];
                cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            }
            break;
        }
        case JTSettingsSectionAbout: {
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            if (indexPath.row == 0) {
                cell.textLabel.text = @"JellyTunes Version";
                cell.detailTextLabel.text = @"1.0.0 (iOS 6 Native)";
            } else {
                cell.textLabel.text = @"System";
                cell.detailTextLabel.text = [NSString stringWithFormat:@"iOS %@", [UIDevice currentDevice].systemVersion];
            }
            break;
        }
    }
    return cell;
}

#pragma mark - Actions

- (void)switchChanged:(UISwitch *)sw {
    JTSettings *s = [JTSettings sharedSettings];
    if (sw.tag == 100) s.showAlbumArt = sw.isOn;
    else if (sw.tag == 101) s.offlineMode = sw.isOn;
    else if (sw.tag == 102) s.preferDownloadedFiles = sw.isOn;
    else if (sw.tag == 103) s.allowUntrustedHTTPS = sw.isOn;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];

    if (indexPath.section == JTSettingsSectionAccount && indexPath.row == 2) {
        [[JTAudioPlayer sharedPlayer] stop];
        [[JTSettings sharedSettings] clearSession];
        if (self.onLogout) self.onLogout();
    } else if (indexPath.section == JTSettingsSectionStreaming) {
        if (indexPath.row == 0) {
            UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:@"Playback Mode"
                                                               delegate:self
                                                      cancelButtonTitle:@"Cancel"
                                                 destructiveButtonTitle:nil
                                                      otherButtonTitles:@"Auto (Direct + Transcode)", @"Direct Play Only", @"Always Transcode", nil];
            sheet.tag = 1;
            [sheet showInView:self.view];
        } else if (indexPath.row == 1) {
            UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:@"Transcode Codec"
                                                               delegate:self
                                                      cancelButtonTitle:@"Cancel"
                                                 destructiveButtonTitle:nil
                                                      otherButtonTitles:@"MP3 (Best iOS 7 Compatibility)", @"AAC", nil];
            sheet.tag = 2;
            [sheet showInView:self.view];
        } else if (indexPath.row == 2) {
            UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:@"Max Transcode Bitrate"
                                                               delegate:self
                                                      cancelButtonTitle:@"Cancel"
                                                 destructiveButtonTitle:nil
                                                      otherButtonTitles:@"128 kbps", @"192 kbps", @"256 kbps", @"320 kbps", nil];
            sheet.tag = 3;
            [sheet showInView:self.view];
        }
    } else if (indexPath.section == JTSettingsSectionAppearance && indexPath.row == 1) {
        UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:@"Choose Theme"
                                                           delegate:self
                                                  cancelButtonTitle:nil
                                             destructiveButtonTitle:nil
                                                  otherButtonTitles:nil];
        for (JTTheme *t in [JTTheme allThemes]) {
            [sheet addButtonWithTitle:t.name];
        }
        sheet.cancelButtonIndex = [sheet addButtonWithTitle:@"Cancel"];
        sheet.tag = 4;
        [sheet showInView:self.view];
    } else if (indexPath.section == JTSettingsSectionStorage) {
        if (indexPath.row == 0) {
            [[JTDownloadManager sharedManager] deleteAllDownloads];
            [self.tableView reloadData];
            [JTUIHelpers showAlertWithTitle:@"Deleted" message:@"All offline music downloads removed."];
        } else if (indexPath.row == 1) {
            [[JTImageCache sharedCache] clearCache];
            [self.tableView reloadData];
            [JTUIHelpers showAlertWithTitle:@"Cleared" message:@"Artwork cache cleared."];
        } else if (indexPath.row == 2) {
            [[JTJellyfinClient sharedClient] clearMetadataCache];
            [self.tableView reloadData];
            [JTUIHelpers showAlertWithTitle:@"Cleared" message:@"Cached playlists cleared."];
        }
    } else if (indexPath.section == JTSettingsSectionSecurity && indexPath.row == 1) {
        JTErrorConsoleViewController *console = [[JTErrorConsoleViewController alloc] init];
        [self.navigationController pushViewController:console animated:YES];
    }
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == actionSheet.cancelButtonIndex) return;
    JTSettings *s = [JTSettings sharedSettings];

    if (actionSheet.tag == 1) {
        s.streamingMode = (JTStreamingMode)buttonIndex;
    } else if (actionSheet.tag == 2) {
        s.transcodeCodec = (buttonIndex == 0) ? @"mp3" : @"aac";
    } else if (actionSheet.tag == 3) {
        NSArray *rates = @[@(128000), @(192000), @(256000), @(320000)];
        if (buttonIndex >= 0 && buttonIndex < (NSInteger)rates.count) {
            s.transcodeBitrate = [rates[buttonIndex] integerValue];
        }
    } else if (actionSheet.tag == 4) {
        s.selectedThemeIndex = buttonIndex;
    }
    [self.tableView reloadData];
}

@end
