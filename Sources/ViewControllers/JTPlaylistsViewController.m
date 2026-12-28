#import "JTPlaylistsViewController.h"
#import "JTTrackListViewController.h"
#import "JTJellyfinClient.h"
#import "JTDownloadManager.h"
#import "JTImageCache.h"
#import "JTSettings.h"
#import "JTTheme.h"
#import "JTUIHelpers.h"

@interface JTPlaylistsViewController () <UIAlertViewDelegate, UIActionSheetDelegate>
@property (nonatomic, strong) NSArray *localPlaylists;
@property (nonatomic, strong) NSArray *serverPlaylists;
@property (nonatomic, assign) NSInteger createMode; // 0=local empty, 1=local from downloads, 2=server private, 3=server public
@end

@implementation JTPlaylistsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Playlists";
    [JTUIHelpers configureClassicViewController:self];
    [JTUIHelpers applyThemeToNavigationBar:self.navigationController.navigationBar];
    [JTUIHelpers applyThemeToTableView:self.tableView];

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd
                                                                                           target:self
                                                                                           action:@selector(newPlaylistTapped)];

    UIRefreshControl *rc = [[UIRefreshControl alloc] init];
    [rc addTarget:self action:@selector(loadPlaylists) forControlEvents:UIControlEventValueChanged];
    self.refreshControl = rc;

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:JTThemeDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(loadPlaylists) name:JTSettingsDidChangeNotification object:nil];

    [self loadPlaylists];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.localPlaylists = [[JTJellyfinClient sharedClient] localPlaylists];
    [self.tableView reloadData];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)applyTheme {
    [JTUIHelpers configureClassicViewController:self];
    [JTUIHelpers applyThemeToNavigationBar:self.navigationController.navigationBar];
    [JTUIHelpers applyThemeToTableView:self.tableView];
    [self.tableView reloadData];
}

- (void)loadPlaylists {
    JTJellyfinClient *client = [JTJellyfinClient sharedClient];
    [client detectAndUpdateOfflineMode];
    self.localPlaylists = [client localPlaylists];

    if ([JTSettings sharedSettings].offlineMode) {
        [self.refreshControl endRefreshing];
        self.serverPlaylists = [client cachedPlaylists];
        [self.tableView reloadData];
        return;
    }

    __weak typeof(self) weakSelf = self;
    [client fetchPlaylistsWithCompletion:^(NSArray *playlists, NSError *error) {
        [weakSelf.refreshControl endRefreshing];
        if (error) {
            if ([JTSettings sharedSettings].offlineMode) {
                weakSelf.serverPlaylists = [[JTJellyfinClient sharedClient] cachedPlaylists];
                [weakSelf.tableView reloadData];
            } else {
                [JTUIHelpers showAlertWithTitle:@"Error" message:error.localizedDescription];
            }
            return;
        }
        weakSelf.serverPlaylists = playlists ?: @[];
        [weakSelf.tableView reloadData];
    }];
}

- (void)newPlaylistTapped {
    BOOL isOffline = [JTSettings sharedSettings].offlineMode;
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:@"Create Playlist"
                                                       delegate:self
                                              cancelButtonTitle:nil
                                         destructiveButtonTitle:nil
                                              otherButtonTitles:@"New Local Playlist (Empty)", @"New Local Playlist (From Downloads)", nil];
    if (!isOffline) {
        [sheet addButtonWithTitle:@"New Server Playlist (Private)"];
        [sheet addButtonWithTitle:@"New Server Playlist (Public)"];
    }
    sheet.cancelButtonIndex = [sheet addButtonWithTitle:@"Cancel"];
    sheet.tag = 10;
    [sheet showInView:self.view];
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == actionSheet.cancelButtonIndex) return;
    if (actionSheet.tag == 10) {
        self.createMode = buttonIndex;
        NSString *subtitle = @"Enter a name for the playlist:";
        if (buttonIndex == 1) subtitle = @"Creates a local playlist with all downloaded tracks:";
        else if (buttonIndex == 2) subtitle = @"Creates a private playlist on Jellyfin:";
        else if (buttonIndex == 3) subtitle = @"Creates a public playlist on Jellyfin:";

        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"New Playlist"
                                                        message:subtitle
                                                       delegate:self
                                              cancelButtonTitle:@"Cancel"
                                              otherButtonTitles:@"Create", nil];
        alert.alertViewStyle = UIAlertViewStylePlainTextInput;
        [alert show];
    }
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == alertView.cancelButtonIndex) return;
    NSString *name = [[alertView textFieldAtIndex:0].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (name.length == 0) return;

    JTJellyfinClient *client = [JTJellyfinClient sharedClient];
    if (self.createMode == 0) {
        [client createLocalPlaylistWithName:name tracks:@[]];
        [self loadPlaylists];
    } else if (self.createMode == 1) {
        NSArray *dl = [[JTDownloadManager sharedManager] downloadedTracks];
        [client createLocalPlaylistWithName:name tracks:dl];
        [self loadPlaylists];
    } else {
        BOOL isPublic = (self.createMode == 3);
        __weak typeof(self) weakSelf = self;
        [client createPlaylistWithName:name isPublic:isPublic trackIds:nil completion:^(JTPlaylist *playlist, NSError *error) {
            if (error) {
                [JTUIHelpers showAlertWithTitle:@"Error" message:error.localizedDescription];
            } else {
                [weakSelf loadPlaylists];
            }
        }];
    }
}

#pragma mark - TableView

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 2;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return self.localPlaylists.count;
    return self.serverPlaylists.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return self.localPlaylists.count > 0 ? @"Local Playlists" : nil;
    if (self.serverPlaylists.count > 0) {
        return [JTSettings sharedSettings].offlineMode ? @"Server Playlists (Offline)" : @"Server Playlists";
    }
    return nil;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    NSString *t = [self tableView:tableView titleForHeaderInSection:section];
    return t.length > 0 ? 30.0 : 0.0;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    NSString *t = [self tableView:tableView titleForHeaderInSection:section];
    return [JTUIHelpers headerViewWithTitle:t forTableView:tableView];
}

- (BOOL)isServerPlaylistAvailableOffline:(JTPlaylist *)pl {
    if (![JTSettings sharedSettings].offlineMode) return YES;
    NSArray *cached = [[JTJellyfinClient sharedClient] cachedTracksForPlaylistId:pl.itemId];
    if (cached.count == 0) return NO;
    JTDownloadManager *dm = [JTDownloadManager sharedManager];
    for (JTTrack *t in cached) {
        if ([dm isTrackDownloaded:t.itemId]) return YES;
    }
    return NO;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cid = @"PlaylistCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cid];
    }

    JTPlaylist *pl = (indexPath.section == 0)
        ? self.localPlaylists[indexPath.row]
        : self.serverPlaylists[indexPath.row];

    BOOL available = (indexPath.section == 0) || [self isServerPlaylistAvailableOffline:pl];
    [JTUIHelpers styleCell:cell enabled:available];
    cell.accessoryType = available ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;

    cell.textLabel.text = pl.name;
    NSString *suffix = pl.isLocal ? @" • On Device" : (pl.isPublic ? @" • Public" : @"");
    if (!available) suffix = @" • Offline Unavailable";
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%ld track(s)%@", (long)pl.trackCount, suffix];

    if (!pl.isLocal && [JTSettings sharedSettings].showAlbumArt) {
        UIImage *cached = [[JTImageCache sharedCache] cachedImageForItemId:pl.itemId maxWidth:100];
        cell.imageView.image = cached;
        if (!cached) {
            __weak UITableView *weakTV = tableView;
            [[JTImageCache sharedCache] loadImageForItemId:pl.itemId maxWidth:100 completion:^(UIImage *image) {
                UITableViewCell *visible = [weakTV cellForRowAtIndexPath:indexPath];
                if (visible && image) {
                    visible.imageView.image = image;
                    [visible setNeedsLayout];
                }
            }];
        }
    } else {
        cell.imageView.image = nil;
    }

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    JTPlaylist *pl = (indexPath.section == 0)
        ? self.localPlaylists[indexPath.row]
        : self.serverPlaylists[indexPath.row];

    if (indexPath.section == 1 && ![self isServerPlaylistAvailableOffline:pl]) {
        return;
    }

    JTTrackListSourceType st = pl.isLocal ? JTTrackListSourceLocalPlaylist : JTTrackListSourcePlaylist;
    JTTrackListViewController *vc = [[JTTrackListViewController alloc] initWithSourceType:st
                                                                                   itemId:pl.itemId
                                                                                    title:pl.name];
    [self.navigationController pushViewController:vc animated:YES];
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    return (indexPath.section == 0);
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle == UITableViewCellEditingStyleDelete && indexPath.section == 0) {
        JTPlaylist *pl = self.localPlaylists[indexPath.row];
        [[JTJellyfinClient sharedClient] deleteLocalPlaylistId:pl.itemId];
        [self loadPlaylists];
    }
}

@end
