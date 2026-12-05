#import "JTMusicLibraryViewController.h"
#import "JTTrackListViewController.h"
#import "JTJellyfinClient.h"
#import "JTImageCache.h"
#import "JTAudioPlayer.h"
#import "JTSettings.h"
#import "JTTheme.h"
#import "JTUIHelpers.h"

@interface JTMusicLibraryViewController () <UISearchBarDelegate>
@property (nonatomic, strong) UISegmentedControl *modeControl;
@property (nonatomic, strong) UISearchBar *searchBar;
@property (nonatomic, strong) NSArray *items;
@property (nonatomic, copy) NSString *currentSearch;
@end

@implementation JTMusicLibraryViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    [JTUIHelpers configureClassicViewController:self];
    [JTUIHelpers applyThemeToNavigationBar:self.navigationController.navigationBar];
    [JTUIHelpers applyThemeToTableView:self.tableView];

    self.modeControl = [[UISegmentedControl alloc] initWithItems:@[@"Albums", @"Artists", @"Songs"]];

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
    [[NSNotificationCenter defaultCenter] addObserver:self.tableView selector:@selector(reloadData) name:JTSettingsDidChangeNotification object:nil];

    [self reloadLibrary];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [[NSNotificationCenter defaultCenter] removeObserver:self.tableView];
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
    [self reloadLibrary];
}

- (void)reloadLibrary {
    if ([JTSettings sharedSettings].offlineMode) {
        [self.refreshControl endRefreshing];
        self.items = @[];
        [self.tableView reloadData];
        return;
    }

    NSInteger seg = self.modeControl.selectedSegmentIndex;
    NSString *query = self.currentSearch;
    __weak typeof(self) weakSelf = self;

    void (^done)(NSArray *, NSError *) = ^(NSArray *results, NSError *error) {
        [weakSelf.refreshControl endRefreshing];
        if (error) {
            [JTUIHelpers showAlertWithTitle:@"Connection Error" message:error.localizedDescription];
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

#pragma mark - UISearchBarDelegate

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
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

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.items.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cid = @"LibraryCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cid];
    }
    [JTUIHelpers styleCell:cell];

    id obj = self.items[indexPath.row];
    NSString *artItemId = nil;

    if ([obj isKindOfClass:[JTAlbum class]]) {
        JTAlbum *album = (JTAlbum *)obj;
        cell.textLabel.text = album.name;
        cell.detailTextLabel.text = album.year > 0
            ? [NSString stringWithFormat:@"%@ (%ld)", album.artist, (long)album.year]
            : album.artist;
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        artItemId = album.itemId;
    } else if ([obj isKindOfClass:[JTArtist class]]) {
        JTArtist *artist = (JTArtist *)obj;
        cell.textLabel.text = artist.name;
        cell.detailTextLabel.text = @"Artist";
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        artItemId = artist.itemId;
    } else if ([obj isKindOfClass:[JTTrack class]]) {
        JTTrack *track = (JTTrack *)obj;
        cell.textLabel.text = track.title;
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
    id obj = self.items[indexPath.row];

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
        [[JTAudioPlayer sharedPlayer] playTracks:self.items startingAtIndex:indexPath.row];
    }
}

@end
