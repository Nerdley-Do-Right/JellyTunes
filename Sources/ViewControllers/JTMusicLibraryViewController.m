#import "JTMusicLibraryViewController.h"
#import "JTTrackListViewController.h"
#import "JTJellyfinClient.h"
#import "JTDownloadManager.h"
#import "JTImageCache.h"
#import "JTAudioPlayer.h"
#import "JTSettings.h"
#import "JTTheme.h"
#import "JTUIHelpers.h"

@interface JTMusicLibraryViewController () <UISearchBarDelegate>
@property (nonatomic, strong) UISegmentedControl *modeControl;
@property (nonatomic, strong) UISearchBar *searchBar;
@property (nonatomic, strong) NSArray *items;
@property (nonatomic, strong) NSArray *forYouSections; // array of @{@"title": ..., @"items": ...}
@property (nonatomic, copy) NSString *currentSearch;
@property (nonatomic, strong) NSSet *downloadedAlbumIds;
@property (nonatomic, strong) NSSet *downloadedArtistIds;
@end

@implementation JTMusicLibraryViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    [JTUIHelpers configureClassicViewController:self];
    [JTUIHelpers applyThemeToNavigationBar:self.navigationController.navigationBar];
    [JTUIHelpers applyThemeToTableView:self.tableView];

    self.modeControl = [[UISegmentedControl alloc] initWithItems:@[@"Albums", @"Artists", @"Songs", @"For You"]];
    self.modeControl.segmentedControlStyle = UISegmentedControlStyleBar;
    self.modeControl.selectedSegmentIndex = 0;
    self.modeControl.tintColor = [JTTheme currentTheme].navBarBottomColor;
    [self.modeControl addTarget:self action:@selector(segmentChanged:) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.titleView = self.modeControl;

    self.searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 44.0)];
    self.searchBar.placeholder = @"Search music library...";
    self.searchBar.delegate = self;
    self.searchBar.showsCancelButton = YES;
    self.searchBar.tintColor = [JTTheme currentTheme].navBarBottomColor;
    self.searchBar.barStyle = [JTTheme currentTheme].isDarkTheme ? UIBarStyleBlack : UIBarStyleDefault;
    self.tableView.tableHeaderView = self.searchBar;

    UIRefreshControl *rc = [[UIRefreshControl alloc] init];
    [rc addTarget:self action:@selector(reloadLibrary) forControlEvents:UIControlEventValueChanged];
    self.refreshControl = rc;

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:JTThemeDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(settingsChanged) name:JTSettingsDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshOfflineIndex) name:JTDownloadsDidUpdateNotification object:nil];

    [self refreshOfflineIndex];
    [self reloadLibrary];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)refreshOfflineIndex {
    NSMutableSet *alb = [NSMutableSet set];
    NSMutableSet *art = [NSMutableSet set];
    for (JTTrack *t in [[JTDownloadManager sharedManager] downloadedTracks]) {
        if (t.albumId.length > 0) [alb addObject:t.albumId];
        if (t.artistId.length > 0) [art addObject:t.artistId];
    }
    self.downloadedAlbumIds = alb;
    self.downloadedArtistIds = art;
    [self.tableView reloadData];
}

- (void)settingsChanged {
    BOOL isOffline = [JTSettings sharedSettings].offlineMode;
    self.searchBar.userInteractionEnabled = !isOffline;
    self.searchBar.alpha = isOffline ? 0.5 : 1.0;
    self.searchBar.placeholder = isOffline ? @"Offline Mode (Search disabled)" : @"Search music library...";
    if (isOffline && self.modeControl.selectedSegmentIndex == 3) {
        [self loadForYou];
    } else {
        [self.tableView reloadData];
    }
}

- (void)applyTheme {
    [JTUIHelpers configureClassicViewController:self];
    [JTUIHelpers applyThemeToNavigationBar:self.navigationController.navigationBar];
    [JTUIHelpers applyThemeToTableView:self.tableView];
    self.modeControl.tintColor = [JTTheme currentTheme].navBarBottomColor;
    self.searchBar.tintColor = [JTTheme currentTheme].navBarBottomColor;
    self.searchBar.barStyle = [JTTheme currentTheme].isDarkTheme ? UIBarStyleBlack : UIBarStyleDefault;
    [self.tableView reloadData];
}

- (void)segmentChanged:(id)sender {
    BOOL showSearch = (self.modeControl.selectedSegmentIndex != 3);
    self.tableView.tableHeaderView = showSearch ? self.searchBar : nil;
    [self reloadLibrary];
}

- (void)reloadLibrary {
    [[JTJellyfinClient sharedClient] detectAndUpdateOfflineMode];
    [self refreshOfflineIndex];

    BOOL isOffline = [JTSettings sharedSettings].offlineMode;
    self.searchBar.userInteractionEnabled = !isOffline;
    self.searchBar.alpha = isOffline ? 0.5 : 1.0;
    self.searchBar.placeholder = isOffline ? @"Offline Mode (Search disabled)" : @"Search music library...";

    NSInteger seg = self.modeControl.selectedSegmentIndex;
    if (seg == 3) {
        [self loadForYou];
        return;
    }

    if (isOffline) {
        [self.refreshControl endRefreshing];
        if (seg == 2 && self.items.count == 0) {
            self.items = [[JTDownloadManager sharedManager] downloadedTracks];
        }
        [self.tableView reloadData];
        return;
    }

    NSString *query = self.currentSearch;
    __weak typeof(self) weakSelf = self;

    void (^done)(NSArray *, NSError *) = ^(NSArray *results, NSError *error) {
        [weakSelf.refreshControl endRefreshing];
        if (error) {
            if ([JTSettings sharedSettings].offlineMode) {
                [weakSelf settingsChanged];
            } else {
                [JTUIHelpers showAlertWithTitle:@"Connection Error" message:error.localizedDescription];
            }
            return;
        }
        weakSelf.items = results ?: @[];
        [weakSelf.tableView reloadData];
    };

    JTJellyfinClient *client = [JTJellyfinClient sharedClient];
    if (seg == 0) {
        [client fetchAlbumsWithSearch:query completion:done];
    } else if (seg == 1) {
        [client fetchArtistsWithSearch:query completion:done];
    } else {
        [client fetchAllTracksWithSearch:query limit:250 completion:done];
    }
}

- (void)loadForYou {
    JTJellyfinClient *client = [JTJellyfinClient sharedClient];
    if ([JTSettings sharedSettings].offlineMode) {
        [self.refreshControl endRefreshing];
        NSArray *dl = [[JTDownloadManager sharedManager] downloadedTracks];
        NSMutableArray *favs = [NSMutableArray array];
        for (JTTrack *t in dl) {
            if (t.isFavorite || [client isLocalFavoriteItemId:t.itemId]) {
                [favs addObject:t];
            }
        }
        NSMutableArray *sections = [NSMutableArray array];
        if (favs.count > 0) [sections addObject:@{@"title": @"Offline Favorites", @"items": favs}];
        if (dl.count > 0) [sections addObject:@{@"title": @"Downloaded Tracks", @"items": dl}];
        self.forYouSections = sections;
        [self.tableView reloadData];
        return;
    }

    __block NSArray *favTracks = nil;
    __block NSArray *recentTracks = nil;
    __block NSArray *mostPlayed = nil;
    __block NSArray *latestAlbums = nil;

    dispatch_group_t grp = dispatch_group_create();

    dispatch_group_enter(grp);
    [client fetchFavoriteTracksWithCompletion:^(NSArray *tracks, NSError *error) {
        favTracks = tracks ?: @[];
        dispatch_group_leave(grp);
    }];

    dispatch_group_enter(grp);
    [client fetchRecentlyPlayedTracksWithLimit:12 completion:^(NSArray *tracks, NSError *error) {
        recentTracks = tracks ?: @[];
        dispatch_group_leave(grp);
    }];

    dispatch_group_enter(grp);
    [client fetchMostPlayedTracksWithLimit:12 completion:^(NSArray *tracks, NSError *error) {
        mostPlayed = tracks ?: @[];
        dispatch_group_leave(grp);
    }];

    dispatch_group_enter(grp);
    [client fetchLatestAlbumsWithLimit:12 completion:^(NSArray *albums, NSError *error) {
        latestAlbums = albums ?: @[];
        dispatch_group_leave(grp);
    }];

    __weak typeof(self) weakSelf = self;
    dispatch_group_notify(grp, dispatch_get_main_queue(), ^{
        [weakSelf.refreshControl endRefreshing];
        NSMutableArray *sections = [NSMutableArray array];
        if (favTracks.count > 0) [sections addObject:@{@"title": @"Favorites", @"items": favTracks}];
        if (recentTracks.count > 0) [sections addObject:@{@"title": @"Recently Played", @"items": recentTracks}];
        if (mostPlayed.count > 0) [sections addObject:@{@"title": @"Most Played", @"items": mostPlayed}];
        if (latestAlbums.count > 0) [sections addObject:@{@"title": @"Latest Additions", @"items": latestAlbums}];
        weakSelf.forYouSections = sections;
        [weakSelf.tableView reloadData];
    });
}

#pragma mark - UISearchBarDelegate

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
    if ([JTSettings sharedSettings].offlineMode) return;
    self.currentSearch = searchBar.text;
    [self reloadLibrary];
}

- (void)searchBarCancelButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
    if (searchBar.text.length > 0) {
        searchBar.text = @"";
        self.currentSearch = nil;
        [self reloadLibrary];
    }
}

#pragma mark - TableView

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    if (self.modeControl.selectedSegmentIndex == 3) {
        return self.forYouSections.count;
    }
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (self.modeControl.selectedSegmentIndex == 3) {
        NSArray *arr = self.forYouSections[section][@"items"];
        return arr.count;
    }
    return self.items.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (self.modeControl.selectedSegmentIndex == 3) {
        return self.forYouSections[section][@"title"];
    }
    if ([JTSettings sharedSettings].offlineMode) {
        return @"Offline Mode — Only downloaded items are available";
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

- (BOOL)isObjectAvailableOffline:(id)obj {
    if (![JTSettings sharedSettings].offlineMode) return YES;
    if ([obj isKindOfClass:[JTAlbum class]]) {
        return [self.downloadedAlbumIds containsObject:((JTAlbum *)obj).itemId];
    } else if ([obj isKindOfClass:[JTArtist class]]) {
        return [self.downloadedArtistIds containsObject:((JTArtist *)obj).itemId];
    } else if ([obj isKindOfClass:[JTTrack class]]) {
        return [[JTDownloadManager sharedManager] isTrackDownloaded:((JTTrack *)obj).itemId];
    }
    return NO;
}

- (id)objectAtIndexPath:(NSIndexPath *)indexPath {
    if (self.modeControl.selectedSegmentIndex == 3) {
        NSArray *arr = self.forYouSections[indexPath.section][@"items"];
        return arr[indexPath.row];
    }
    return self.items[indexPath.row];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cid = @"LibraryCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cid];
    }

    id obj = [self objectAtIndexPath:indexPath];
    BOOL available = [self isObjectAvailableOffline:obj];
    [JTUIHelpers styleCell:cell enabled:available];

    NSString *artItemId = nil;

    if ([obj isKindOfClass:[JTAlbum class]]) {
        JTAlbum *album = (JTAlbum *)obj;
        NSString *fav = album.isFavorite ? @"★ " : @"";
        cell.textLabel.text = [NSString stringWithFormat:@"%@%@", fav, album.name];
        cell.detailTextLabel.text = album.year > 0
            ? [NSString stringWithFormat:@"%@ (%ld)", album.artist, (long)album.year]
            : album.artist;
        cell.accessoryType = available ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;
        artItemId = album.itemId;
    } else if ([obj isKindOfClass:[JTArtist class]]) {
        JTArtist *artist = (JTArtist *)obj;
        cell.textLabel.text = artist.name;
        cell.detailTextLabel.text = available ? @"Artist" : @"Artist • Offline Unavailable";
        cell.accessoryType = available ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;
        artItemId = artist.itemId;
    } else if ([obj isKindOfClass:[JTTrack class]]) {
        JTTrack *track = (JTTrack *)obj;
        BOOL isFav = track.isFavorite || [[JTJellyfinClient sharedClient] isLocalFavoriteItemId:track.itemId];
        NSString *fav = isFav ? @"★ " : @"";
        cell.textLabel.text = [NSString stringWithFormat:@"%@%@", fav, track.title];
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ • %@ • %@", track.artist, track.album, [track formattedDuration]];
        cell.accessoryType = UITableViewCellAccessoryNone;
        artItemId = [track artworkItemId];
    }

    if ([JTSettings sharedSettings].showAlbumArt && artItemId.length > 0) {
        UIImage *cached = [[JTImageCache sharedCache] cachedImageForItemId:artItemId maxWidth:100];
        cell.imageView.image = cached;
        if (!cached) {
            __weak UITableView *weakTV = tableView;
            [[JTImageCache sharedCache] loadImageForItemId:artItemId maxWidth:100 completion:^(UIImage *image) {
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
    id obj = [self objectAtIndexPath:indexPath];
    if (![self isObjectAvailableOffline:obj]) return;

    if ([obj isKindOfClass:[JTAlbum class]]) {
        JTAlbum *album = (JTAlbum *)obj;
        JTTrackListViewController *vc = [[JTTrackListViewController alloc] initWithSourceType:JTTrackListSourceAlbum
                                                                                       itemId:album.itemId
                                                                                        title:album.name];
        [self.navigationController pushViewController:vc animated:YES];
    } else if ([obj isKindOfClass:[JTArtist class]]) {
        JTArtist *artist = (JTArtist *)obj;
        JTTrackListViewController *vc = [[JTTrackListViewController alloc] initWithSourceType:JTTrackListSourceArtist
                                                                                       itemId:artist.itemId
                                                                                        title:artist.name];
        [self.navigationController pushViewController:vc animated:YES];
    } else if ([obj isKindOfClass:[JTTrack class]]) {
        NSArray *pool = (self.modeControl.selectedSegmentIndex == 3)
            ? self.forYouSections[indexPath.section][@"items"]
            : self.items;
        [[JTAudioPlayer sharedPlayer] playTracks:pool startingAtIndex:indexPath.row];
    }
}

@end
