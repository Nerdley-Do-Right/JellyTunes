#import "JTTrackListViewController.h"
#import "JTJellyfinClient.h"
#import "JTAudioPlayer.h"
#import "JTDownloadManager.h"
#import "JTImageCache.h"
#import "JTSettings.h"
#import "JTTheme.h"
#import "JTUIHelpers.h"

@interface JTTrackListViewController () <UIActionSheetDelegate, UIAlertViewDelegate>
@property (nonatomic, assign) JTTrackListSourceType sourceType;
@property (nonatomic, copy) NSString *itemId;
@property (nonatomic, strong) NSArray *tracks;
@property (nonatomic, strong) JTTrack *selectedTrackForAction;
@property (nonatomic, strong) NSArray *availablePlaylists;
@end

@implementation JTTrackListViewController

- (instancetype)initWithSourceType:(JTTrackListSourceType)sourceType
                            itemId:(NSString *)itemId
                             title:(NSString *)title {
    self = [super initWithStyle:UITableViewStylePlain];
    if (self) {
        _sourceType = sourceType;
        _itemId = [itemId copy];
        self.title = title ?: @"Tracks";
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    [JTUIHelpers configureClassicViewController:self];
    [JTUIHelpers applyThemeToTableView:self.tableView];
    [self setupHeaderControls];

    UIRefreshControl *rc = [[UIRefreshControl alloc] init];
    [rc addTarget:self action:@selector(loadTracks) forControlEvents:UIControlEventValueChanged];
    self.refreshControl = rc;

    [[NSNotificationCenter defaultCenter] addObserver:self.tableView
                                             selector:@selector(reloadData)
                                                 name:JTDownloadsDidUpdateNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self.tableView
                                             selector:@selector(reloadData)
                                                 name:JTDownloadsProgressNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(applyTheme)
                                                 name:JTThemeDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self.tableView
                                             selector:@selector(reloadData)
                                                 name:JTSettingsDidChangeNotification
                                               object:nil];

    [self loadTracks];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [[NSNotificationCenter defaultCenter] removeObserver:self.tableView];
}

- (void)applyTheme {
    [JTUIHelpers configureClassicViewController:self];
    [JTUIHelpers applyThemeToTableView:self.tableView];
    [self setupHeaderControls];
    [self.tableView reloadData];
}

- (void)setupHeaderControls {
    JTTheme *theme = [JTTheme currentTheme];
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 54.0)];
    header.backgroundColor = theme.backgroundColor;
    header.autoresizingMask = UIViewAutoresizingFlexibleWidth;

    CGFloat pad = 10.0;
    CGFloat w = header.bounds.size.width;
    CGFloat btnW = floor((w - pad * 4) / 3.0);

    UIButton *playBtn = [JTUIHelpers makeGlossyButtonWithTitle:@"Play All"
                                                      topColor:theme.navBarTopColor
                                                   bottomColor:theme.navBarBottomColor];
    playBtn.frame = CGRectMake(pad, 8.0, btnW, 36.0);
    playBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleRightMargin;
    [playBtn addTarget:self action:@selector(playAllTapped) forControlEvents:UIControlEventTouchUpInside];
    [header addSubview:playBtn];

    UIButton *shufBtn = [JTUIHelpers makeGlossyButtonWithTitle:@"Shuffle"
                                                      topColor:theme.miniPlayerTopColor
                                                   bottomColor:theme.miniPlayerBottomColor];
    shufBtn.frame = CGRectMake(pad * 2 + btnW, 8.0, btnW, 36.0);
    shufBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    [shufBtn addTarget:self action:@selector(shuffleAllTapped) forControlEvents:UIControlEventTouchUpInside];
    [header addSubview:shufBtn];

    UIButton *dlBtn = [JTUIHelpers makeGlossyButtonWithTitle:@"Download"
                                                    topColor:theme.miniPlayerTopColor
                                                 bottomColor:theme.miniPlayerBottomColor];
    dlBtn.frame = CGRectMake(pad * 3 + btnW * 2, 8.0, btnW, 36.0);
    dlBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleLeftMargin;
    [dlBtn addTarget:self action:@selector(downloadAllTapped) forControlEvents:UIControlEventTouchUpInside];
    [header addSubview:dlBtn];

    self.tableView.tableHeaderView = header;
}

- (void)loadTracks {
    if ([JTSettings sharedSettings].offlineMode && self.sourceType == JTTrackListSourcePlaylist) {
        [self.refreshControl endRefreshing];
        self.tracks = [[JTJellyfinClient sharedClient] cachedTracksForPlaylistId:self.itemId];
        [self.tableView reloadData];
        return;
    }

    __weak typeof(self) weakSelf = self;
    void (^done)(NSArray *, NSError *) = ^(NSArray *tracks, NSError *error) {
        [weakSelf.refreshControl endRefreshing];
        if (error) {
            if ([JTSettings sharedSettings].offlineMode && weakSelf.sourceType == JTTrackListSourcePlaylist) {
                weakSelf.tracks = [[JTJellyfinClient sharedClient] cachedTracksForPlaylistId:weakSelf.itemId];
                [weakSelf.tableView reloadData];
            } else {
                [JTUIHelpers showAlertWithTitle:@"Error" message:error.localizedDescription];
            }
            return;
        }
        weakSelf.tracks = tracks ?: @[];
        [weakSelf.tableView reloadData];
    };

    JTJellyfinClient *client = [JTJellyfinClient sharedClient];
    if (self.sourceType == JTTrackListSourceAlbum) {
        [client fetchTracksForAlbumId:self.itemId completion:done];
    } else if (self.sourceType == JTTrackListSourceArtist) {
        [client fetchTracksForArtistId:self.itemId completion:done];
    } else {
        [client fetchTracksForPlaylistId:self.itemId completion:done];
    }
}

#pragma mark - Header Actions

- (void)playAllTapped {
    if (self.tracks.count == 0) return;
    [JTAudioPlayer sharedPlayer].shuffleEnabled = NO;
    [[JTAudioPlayer sharedPlayer] playTracks:self.tracks startingAtIndex:0];
}

- (void)shuffleAllTapped {
    if (self.tracks.count == 0) return;
    [JTAudioPlayer sharedPlayer].shuffleEnabled = YES;
    NSInteger randomIdx = arc4random_uniform((u_int32_t)self.tracks.count);
    [[JTAudioPlayer sharedPlayer] playTracks:self.tracks startingAtIndex:randomIdx];
}

- (void)downloadAllTapped {
    if (self.tracks.count == 0) return;
    [[JTDownloadManager sharedManager] downloadTracks:self.tracks];
    [JTUIHelpers showAlertWithTitle:@"Downloads Queued"
                            message:[NSString stringWithFormat:@"Downloading %lu track(s) for offline playback.", (unsigned long)self.tracks.count]];
}

#pragma mark - TableView

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.tracks.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cid = @"TrackCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cid];
    }
    [JTUIHelpers styleCell:cell];

    JTTrack *track = self.tracks[indexPath.row];
    JTDownloadManager *dm = [JTDownloadManager sharedManager];
    BOOL isDownloaded = [dm isTrackDownloaded:track.itemId];
    BOOL isDownloading = [dm isTrackDownloading:track.itemId];
    BOOL isOffline = [JTSettings sharedSettings].offlineMode;
    BOOL available = !isOffline || isDownloaded;

    NSString *status = @"";
    if (isDownloaded) {
        status = @" • Offline";
    } else if (isDownloading) {
        NSInteger pct = (NSInteger)roundf([dm progressForTrackId:track.itemId] * 100.0f);
        status = [NSString stringWithFormat:@" • Downloading %ld%%", (long)pct];
    } else if (isOffline) {
        status = @" • Not Downloaded";
    }

    cell.textLabel.text = track.trackNumber > 0
        ? [NSString stringWithFormat:@"%ld. %@", (long)track.trackNumber, track.title]
        : track.title;
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ • %@%@", track.artist, [track formattedDuration], status];

    if (!available) {
        cell.textLabel.textColor = [UIColor grayColor];
        cell.detailTextLabel.textColor = [UIColor lightGrayColor];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    } else {
        cell.selectionStyle = UITableViewCellSelectionStyleBlue;
    }

    UIButton *moreBtn = [UIButton buttonWithType:UIButtonTypeDetailDisclosure];
    moreBtn.tag = indexPath.row;
    [moreBtn addTarget:self action:@selector(moreTapped:) forControlEvents:UIControlEventTouchUpInside];
    cell.accessoryView = moreBtn;

    if ([JTSettings sharedSettings].showAlbumArt) {
        UIImage *cached = [[JTImageCache sharedCache] cachedImageForItemId:[track artworkItemId] maxWidth:100];
        cell.imageView.image = cached;
        if (!cached) {
            __weak UITableView *weakTV = tableView;
            [[JTImageCache sharedCache] loadImageForItemId:[track artworkItemId] maxWidth:100 completion:^(UIImage *image) {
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
    JTTrack *track = self.tracks[indexPath.row];
    if ([JTSettings sharedSettings].offlineMode && ![[JTDownloadManager sharedManager] isTrackDownloaded:track.itemId]) {
        return;
    }
    [[JTAudioPlayer sharedPlayer] playTracks:self.tracks startingAtIndex:indexPath.row];
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    return (self.sourceType == JTTrackListSourcePlaylist);
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle == UITableViewCellEditingStyleDelete && self.sourceType == JTTrackListSourcePlaylist) {
        JTTrack *track = self.tracks[indexPath.row];
        NSString *entryId = track.playlistItemId.length > 0 ? track.playlistItemId : track.itemId;
        __weak typeof(self) weakSelf = self;
        [[JTJellyfinClient sharedClient] removeEntryIds:@[entryId] fromPlaylistId:self.itemId completion:^(BOOL success, NSError *error) {
            if (success) {
                [weakSelf loadTracks];
            } else {
                [JTUIHelpers showAlertWithTitle:@"Error" message:error.localizedDescription ?: @"Could not remove track."];
            }
        }];
    }
}

#pragma mark - Track Actions (Play Next, Queue, Playlist, Download)

- (void)moreTapped:(UIButton *)sender {
    if (sender.tag < 0 || sender.tag >= (NSInteger)self.tracks.count) return;
    self.selectedTrackForAction = self.tracks[sender.tag];

    BOOL isDownloaded = [[JTDownloadManager sharedManager] isTrackDownloaded:self.selectedTrackForAction.itemId];
    NSString *dlTitle = isDownloaded ? @"Delete Download" : @"Download for Offline";

    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:self.selectedTrackForAction.title
                                                       delegate:self
                                              cancelButtonTitle:@"Cancel"
                                         destructiveButtonTitle:nil
                                              otherButtonTitles:@"Play Next", @"Add to Queue", @"Add to Playlist...", dlTitle, nil];
    sheet.tag = 1;
    [sheet showInView:self.view];
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == actionSheet.cancelButtonIndex) return;

    if (actionSheet.tag == 1) {
        JTTrack *track = self.selectedTrackForAction;
        if (!track) return;

        if (buttonIndex == 0) {
            [[JTAudioPlayer sharedPlayer] playTrackNext:track];
        } else if (buttonIndex == 1) {
            [[JTAudioPlayer sharedPlayer] enqueueTrack:track];
        } else if (buttonIndex == 2) {
            [self promptAddToPlaylistForTrack:track];
        } else if (buttonIndex == 3) {
            JTDownloadManager *dm = [JTDownloadManager sharedManager];
            if ([dm isTrackDownloaded:track.itemId]) {
                [dm deleteDownloadForTrackId:track.itemId];
            } else {
                [dm downloadTrack:track];
            }
        }
    } else if (actionSheet.tag == 2) {

        if (buttonIndex == 0) {
            UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"New Playlist"
                                                            message:@"Enter playlist name:"
                                                           delegate:self
                                                  cancelButtonTitle:@"Cancel"
                                                  otherButtonTitles:@"Create", nil];
            alert.alertViewStyle = UIAlertViewStylePlainTextInput;
            [alert show];
        } else {
            NSInteger plIndex = buttonIndex - 1;
            if (plIndex >= 0 && plIndex < (NSInteger)self.availablePlaylists.count) {
                JTPlaylist *pl = self.availablePlaylists[plIndex];
                [[JTJellyfinClient sharedClient] addTrackIds:@[self.selectedTrackForAction.itemId]
                                                toPlaylistId:pl.itemId
                                                  completion:^(BOOL success, NSError *error) {
                    if (success) {
                        [JTUIHelpers showAlertWithTitle:@"Added" message:[NSString stringWithFormat:@"Added to \"%@\".", pl.name]];
                    } else {
                        [JTUIHelpers showAlertWithTitle:@"Error" message:error.localizedDescription ?: @"Failed to add to playlist."];
                    }
                }];
            }
        }
    }
}

- (void)promptAddToPlaylistForTrack:(JTTrack *)track {
    __weak typeof(self) weakSelf = self;
    [[JTJellyfinClient sharedClient] fetchPlaylistsWithCompletion:^(NSArray *playlists, NSError *error) {
        if (error) {
            [JTUIHelpers showAlertWithTitle:@"Error" message:error.localizedDescription];
            return;
        }
        weakSelf.availablePlaylists = playlists ?: @[];
        UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:@"Add to Playlist"
                                                           delegate:weakSelf
                                                  cancelButtonTitle:nil
                                             destructiveButtonTitle:nil
                                                  otherButtonTitles:@"+ New Playlist...", nil];
        for (JTPlaylist *pl in weakSelf.availablePlaylists) {
            [sheet addButtonWithTitle:pl.name];
        }
        sheet.cancelButtonIndex = [sheet addButtonWithTitle:@"Cancel"];
        sheet.tag = 2;
        [sheet showInView:weakSelf.view];
    }];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == alertView.cancelButtonIndex) return;
    NSString *name = [[alertView textFieldAtIndex:0].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (name.length == 0 || !self.selectedTrackForAction) return;

    [[JTJellyfinClient sharedClient] createPlaylistWithName:name
                                                   trackIds:@[self.selectedTrackForAction.itemId]
                                                 completion:^(JTPlaylist *playlist, NSError *error) {
        if (error) {
            [JTUIHelpers showAlertWithTitle:@"Error" message:error.localizedDescription];
        } else {
            [JTUIHelpers showAlertWithTitle:@"Playlist Created" message:[NSString stringWithFormat:@"Created \"%@\".", name]];
        }
    }];
}

@end
