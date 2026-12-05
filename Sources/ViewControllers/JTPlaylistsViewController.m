#import "JTPlaylistsViewController.h"
#import "JTTrackListViewController.h"
#import "JTJellyfinClient.h"
#import "JTImageCache.h"
#import "JTSettings.h"
#import "JTTheme.h"
#import "JTUIHelpers.h"

@interface JTPlaylistsViewController () <UIAlertViewDelegate>
@property (nonatomic, strong) NSArray *playlists;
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
    [[NSNotificationCenter defaultCenter] addObserver:self.tableView selector:@selector(reloadData) name:JTSettingsDidChangeNotification object:nil];

    [self loadPlaylists];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [[NSNotificationCenter defaultCenter] removeObserver:self.tableView];
}

- (void)applyTheme {
    [JTUIHelpers configureClassicViewController:self];
    [JTUIHelpers applyThemeToNavigationBar:self.navigationController.navigationBar];
    [JTUIHelpers applyThemeToTableView:self.tableView];
    [self.tableView reloadData];
}

- (void)loadPlaylists {
    if ([JTSettings sharedSettings].offlineMode) {
        [self.refreshControl endRefreshing];
        self.playlists = [[JTJellyfinClient sharedClient] cachedPlaylists];
        [self.tableView reloadData];
        return;
    }

    __weak typeof(self) weakSelf = self;
    [[JTJellyfinClient sharedClient] fetchPlaylistsWithCompletion:^(NSArray *playlists, NSError *error) {
        [weakSelf.refreshControl endRefreshing];
        if (error) {

            if ([JTSettings sharedSettings].offlineMode) {
                weakSelf.playlists = [[JTJellyfinClient sharedClient] cachedPlaylists];
                [weakSelf.tableView reloadData];
            } else {
                [JTUIHelpers showAlertWithTitle:@"Error" message:error.localizedDescription];
            }
            return;
        }
        weakSelf.playlists = playlists ?: @[];
        [weakSelf.tableView reloadData];
    }];
}

- (void)newPlaylistTapped {
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"New Playlist"
                                                    message:@"Enter a name for the new playlist:"
                                                   delegate:self
                                          cancelButtonTitle:@"Cancel"
                                          otherButtonTitles:@"Create", nil];
    alert.alertViewStyle = UIAlertViewStylePlainTextInput;
    [alert show];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == alertView.cancelButtonIndex) return;
    NSString *name = [[alertView textFieldAtIndex:0].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (name.length == 0) return;

    __weak typeof(self) weakSelf = self;
    [[JTJellyfinClient sharedClient] createPlaylistWithName:name trackIds:nil completion:^(JTPlaylist *playlist, NSError *error) {
        if (error) {
            [JTUIHelpers showAlertWithTitle:@"Error" message:error.localizedDescription];
        } else {
            [weakSelf loadPlaylists];
        }
    }];
}

#pragma mark - TableView

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.playlists.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cid = @"PlaylistCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cid];
    }
    [JTUIHelpers styleCell:cell];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;

    JTPlaylist *pl = self.playlists[indexPath.row];
    cell.textLabel.text = pl.name;
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%ld track(s)", (long)pl.trackCount];

    if ([JTSettings sharedSettings].showAlbumArt) {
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
    JTPlaylist *pl = self.playlists[indexPath.row];
    JTTrackListViewController *vc = [[JTTrackListViewController alloc] initWithSourceType:JTTrackListSourcePlaylist
                                                                                   itemId:pl.itemId
                                                                                    title:pl.name];
    [self.navigationController pushViewController:vc animated:YES];
}

@end
