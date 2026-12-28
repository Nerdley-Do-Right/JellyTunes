#import "JTDownloadsViewController.h"
#import "JTDownloadManager.h"
#import "JTAudioPlayer.h"
#import "JTImageCache.h"
#import "JTSettings.h"
#import "JTTheme.h"
#import "JTUIHelpers.h"

@interface JTDownloadsViewController ()
@property (nonatomic, strong) NSArray *activeTracks;
@property (nonatomic, strong) NSArray *tracks;
@end

@implementation JTDownloadsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Downloads";
    [JTUIHelpers configureClassicViewController:self];
    [JTUIHelpers applyThemeToNavigationBar:self.navigationController.navigationBar];
    [JTUIHelpers applyThemeToTableView:self.tableView];

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Play All"
                                                                              style:UIBarButtonItemStyleBordered
                                                                             target:self
                                                                             action:@selector(playAllTapped)];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadDownloads) name:JTDownloadsDidUpdateNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(updateProgressCells) name:JTDownloadsProgressNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:JTThemeDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self.tableView selector:@selector(reloadData) name:JTSettingsDidChangeNotification object:nil];

    [self reloadDownloads];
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

- (void)reloadDownloads {
    JTDownloadManager *dm = [JTDownloadManager sharedManager];
    self.activeTracks = [dm activeDownloadingTracks];
    self.tracks = [dm downloadedTracks];
    [self.tableView reloadData];
}

- (void)updateProgressCells {
    JTDownloadManager *dm = [JTDownloadManager sharedManager];
    for (NSUInteger i = 0; i < self.activeTracks.count; i++) {
        NSIndexPath *ip = [NSIndexPath indexPathForRow:i inSection:0];
        UITableViewCell *cell = [self.tableView cellForRowAtIndexPath:ip];
        if (cell) {
            JTTrack *track = self.activeTracks[i];
            float prog = [dm progressForTrackId:track.itemId];
            UIProgressView *pv = (UIProgressView *)cell.accessoryView;
            if ([pv isKindOfClass:[UIProgressView class]]) {
                pv.progress = prog;
            }
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ • %ld%%", track.artist, (long)roundf(prog * 100.0f)];
        }
    }
}

- (void)playAllTapped {
    if (self.tracks.count == 0) return;
    [[JTAudioPlayer sharedPlayer] playTracks:self.tracks startingAtIndex:0];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 2;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return self.activeTracks.count;
    return self.tracks.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) {
        return self.activeTracks.count > 0
            ? [NSString stringWithFormat:@"Downloading (%lu)", (unsigned long)self.activeTracks.count]
            : nil;
    }
    NSString *sz = [[JTDownloadManager sharedManager] formattedTotalDownloadsSize];
    return [NSString stringWithFormat:@"%lu Offline Track(s) • %@", (unsigned long)self.tracks.count, sz];
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    NSString *title = [self tableView:tableView titleForHeaderInSection:section];
    return title.length > 0 ? 30.0 : 0.0;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    NSString *title = [self tableView:tableView titleForHeaderInSection:section];
    return [JTUIHelpers headerViewWithTitle:title forTableView:tableView];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        static NSString *acid = @"ActiveDownloadCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:acid];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:acid];
        }
        [JTUIHelpers styleCell:cell];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;

        JTTrack *track = self.activeTracks[indexPath.row];
        float prog = [[JTDownloadManager sharedManager] progressForTrackId:track.itemId];
        cell.textLabel.text = track.title;
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ • %ld%%", track.artist, (long)roundf(prog * 100.0f)];

        UIProgressView *pv = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
        pv.frame = CGRectMake(0, 0, 80.0, 9.0);
        pv.progress = prog;
        cell.accessoryView = pv;
        return cell;
    }

    static NSString *cid = @"DownloadCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cid];
    }
    [JTUIHelpers styleCell:cell];
    cell.accessoryView = nil;

    JTTrack *track = self.tracks[indexPath.row];
    cell.textLabel.text = track.title;
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ • %@ • %@", track.artist, track.album, [track formattedDuration]];

    if ([JTSettings sharedSettings].showAlbumArt) {
        NSString *artId = [track artworkItemId];
        UIImage *cached = [[JTImageCache sharedCache] cachedImageForItemId:artId maxWidth:100];
        cell.imageView.image = cached;
        if (!cached) {
            __weak UITableView *weakTV = tableView;
            [[JTImageCache sharedCache] loadImageForItemId:artId maxWidth:100 completion:^(UIImage *image) {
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
    if (indexPath.section == 1) {
        [[JTAudioPlayer sharedPlayer] playTracks:self.tracks startingAtIndex:indexPath.row];
    }
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    return (indexPath.section == 1);
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle == UITableViewCellEditingStyleDelete && indexPath.section == 1) {
        JTTrack *track = self.tracks[indexPath.row];
        [[JTDownloadManager sharedManager] deleteDownloadForTrackId:track.itemId];
    }
}

@end
