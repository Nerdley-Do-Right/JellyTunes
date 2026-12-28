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
@property (nonatomic, strong) NSMutableArray *tracks;
@property (nonatomic, strong) JTTrack *selectedTrackForAction;
@property (nonatomic, strong) NSArray *availablePlaylists;
@property (nonatomic, strong) UIButton *downloadAllButton;
@property (nonatomic, assign) NSInteger activeAlertMode; // 1 = new local playlist, 2 = new server playlist, 3 = rename playlist
@end

@implementation JTTrackListViewController

- (instancetype)initWithSourceType:(JTTrackListSourceType)sourceType
                            itemId:(NSString *)itemId
                             title:(NSString *)title {
    self = [super initWithStyle:UITableViewStylePlain];
    if (self) {
        _sourceType = sourceType;
        _itemId = [itemId copy];
        _tracks = [NSMutableArray array];
        self.title = title ?: @"Tracks";
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    [JTUIHelpers configureClassicViewController:self];
    [JTUIHelpers applyThemeToTableView:self.tableView];
    [self setupHeaderControls];
    [self setupNavBarControls];

    UIRefreshControl *rc = [[UIRefreshControl alloc] init];
    [rc addTarget:self action:@selector(loadTracks) forControlEvents:UIControlEventValueChanged];
    self.refreshControl = rc;

    [[NSNotificationCenter defaultCenter] addObserver:self.tableView
                                             selector:@selector(reloadData)
                                                 name:JTDownloadsDidUpdateNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(updateVisibleDownloadProgress)
                                                 name:JTDownloadsProgressNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(applyTheme)
                                                 name:JTThemeDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(settingsChanged)
                                                 name:JTSettingsDidChangeNotification
                                               object:nil];

    [self loadTracks];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [[NSNotificationCenter defaultCenter] removeObserver:self.tableView];
}

- (void)settingsChanged {
    [self setupHeaderControls];
    [self setupNavBarControls];
    [self.tableView reloadData];
}

- (void)applyTheme {
    [JTUIHelpers configureClassicViewController:self];
    [JTUIHelpers applyThemeToTableView:self.tableView];
    [self setupHeaderControls];
    [self.tableView reloadData];
}

- (void)setupNavBarControls {
    BOOL isPlaylist = (self.sourceType == JTTrackListSourcePlaylist || self.sourceType == JTTrackListSourceLocalPlaylist);
    BOOL isOffline = [JTSettings sharedSettings].offlineMode;
    if (isPlaylist && (self.sourceType == JTTrackListSourceLocalPlaylist || !isOffline)) {
        UIBarButtonItem *renameItem = [[UIBarButtonItem alloc] initWithTitle:@"Rename"
                                                                       style:UIBarButtonItemStyleBordered
                                                                      target:self
                                                                      action:@selector(renamePlaylistTapped)];
        self.navigationItem.rightBarButtonItems = @[self.editButtonItem, renameItem];
    } else {
        self.navigationItem.rightBarButtonItems = nil;
    }
}

- (void)setupHeaderControls {
    JTTheme *theme = [JTTheme currentTheme];
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 54.0)];
    header.backgroundColor = theme.backgroundColor;
    header.autoresizingMask = UIViewAutoresizingFlexibleWidth;

    CGFloat pad = 10.0;
    CGFloat w = header.bounds.size.width;
    CGFloat btnW = floor((w - pad * 4) / 3.0);

    UIColor *playTop = theme.isRainbowTheme ? [UIColor colorWithRed:0.78 green:0.11 blue:0.31 alpha:1.0] : theme.navBarTopColor;
    UIColor *playBot = theme.isRainbowTheme ? [UIColor colorWithRed:0.48 green:0.05 blue:0.18 alpha:1.0] : theme.navBarBottomColor;
    UIColor *shufTop = theme.isRainbowTheme ? [UIColor colorWithRed:0.08 green:0.56 blue:0.39 alpha:1.0] : theme.miniPlayerTopColor;
    UIColor *shufBot = theme.isRainbowTheme ? [UIColor colorWithRed:0.04 green:0.33 blue:0.23 alpha:1.0] : theme.miniPlayerBottomColor;
    UIColor *dlTop   = theme.isRainbowTheme ? [UIColor colorWithRed:0.23 green:0.30 blue:0.79 alpha:1.0] : theme.miniPlayerTopColor;
    UIColor *dlBot   = theme.isRainbowTheme ? [UIColor colorWithRed:0.13 green:0.16 blue:0.48 alpha:1.0] : theme.miniPlayerBottomColor;

    UIButton *playBtn = [JTUIHelpers makeGlossyButtonWithTitle:@"Play All" topColor:playTop bottomColor:playBot];
    playBtn.frame = CGRectMake(pad, 8.0, btnW, 36.0);
    playBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleRightMargin;
    [playBtn addTarget:self action:@selector(playAllTapped) forControlEvents:UIControlEventTouchUpInside];
    [header addSubview:playBtn];

    UIButton *shufBtn = [JTUIHelpers makeGlossyButtonWithTitle:@"Shuffle" topColor:shufTop bottomColor:shufBot];
    shufBtn.frame = CGRectMake(pad * 2 + btnW, 8.0, btnW, 36.0);
    shufBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    [shufBtn addTarget:self action:@selector(shuffleAllTapped) forControlEvents:UIControlEventTouchUpInside];
    [header addSubview:shufBtn];

    UIButton *dlBtn = [JTUIHelpers makeGlossyButtonWithTitle:@"Download" topColor:dlTop bottomColor:dlBot];
    dlBtn.frame = CGRectMake(pad * 3 + btnW * 2, 8.0, btnW, 36.0);
    dlBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleLeftMargin;
    [dlBtn addTarget:self action:@selector(downloadAllTapped) forControlEvents:UIControlEventTouchUpInside];
    BOOL isOffline = [JTSettings sharedSettings].offlineMode;
    dlBtn.enabled = !isOffline;
    dlBtn.alpha = isOffline ? 0.45 : 1.0;
    self.downloadAllButton = dlBtn;
    [header addSubview:dlBtn];

    self.tableView.tableHeaderView = header;
}

- (void)loadTracks {
    if (self.sourceType == JTTrackListSourceLocalPlaylist) {
        [self.refreshControl endRefreshing];
        self.tracks = [[[JTJellyfinClient sharedClient] tracksForLocalPlaylistId:self.itemId] mutableCopy];
        [self.tableView reloadData];
        return;
    }

    if ([JTSettings sharedSettings].offlineMode) {
        [self.refreshControl endRefreshing];
        if (self.sourceType == JTTrackListSourcePlaylist) {
            self.tracks = [[[JTJellyfinClient sharedClient] cachedTracksForPlaylistId:self.itemId] mutableCopy];
        } else {
            NSMutableArray *filtered = [NSMutableArray array];
            for (JTTrack *t in [[JTDownloadManager sharedManager] downloadedTracks]) {
                if (self.sourceType == JTTrackListSourceAlbum && [t.albumId isEqualToString:self.itemId]) {
                    [filtered addObject:t];
                } else if (self.sourceType == JTTrackListSourceArtist && [t.artistId isEqualToString:self.itemId]) {
                    [filtered addObject:t];
                }
            }
            self.tracks = filtered;
        }
        [self.tableView reloadData];
        return;
    }

    __weak typeof(self) weakSelf = self;
    void (^done)(NSArray *, NSError *) = ^(NSArray *tracks, NSError *error) {
        [weakSelf.refreshControl endRefreshing];
        if (error) {
            if ([JTSettings sharedSettings].offlineMode && weakSelf.sourceType == JTTrackListSourcePlaylist) {
                weakSelf.tracks = [[[JTJellyfinClient sharedClient] cachedTracksForPlaylistId:weakSelf.itemId] mutableCopy];
                [weakSelf.tableView reloadData];
            } else {
                [JTUIHelpers showAlertWithTitle:@"Error" message:error.localizedDescription];
            }
            return;
        }
        weakSelf.tracks = [tracks mutableCopy] ?: [NSMutableArray array];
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

- (void)updateVisibleDownloadProgress {
    JTDownloadManager *dm = [JTDownloadManager sharedManager];
    for (NSIndexPath *ip in [self.tableView indexPathsForVisibleRows]) {
        if (ip.row >= (NSInteger)self.tracks.count) continue;
        JTTrack *track = self.tracks[ip.row];
        if ([dm isTrackDownloading:track.itemId]) {
            UITableViewCell *cell = [self.tableView cellForRowAtIndexPath:ip];
            NSInteger pct = (NSInteger)roundf([dm progressForTrackId:track.itemId] * 100.0f);
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ • %@ • Downloading %ld%%",
                                         track.artist, [track formattedDuration], (long)pct];
        }
    }
}

#pragma mark - Header & Nav Actions

- (NSArray *)playableTracks {
    if (![JTSettings sharedSettings].offlineMode) return self.tracks;
    NSMutableArray *avail = [NSMutableArray array];
    JTDownloadManager *dm = [JTDownloadManager sharedManager];
    for (JTTrack *t in self.tracks) {
        if ([dm isTrackDownloaded:t.itemId]) [avail addObject:t];
    }
    return avail;
}

- (void)playAllTapped {
    NSArray *list = [self playableTracks];
    if (list.count == 0) return;
    [JTAudioPlayer sharedPlayer].shuffleEnabled = NO;
    [[JTAudioPlayer sharedPlayer] playTracks:list startingAtIndex:0];
}

- (void)shuffleAllTapped {
    NSArray *list = [self playableTracks];
    if (list.count == 0) return;
    [JTAudioPlayer sharedPlayer].shuffleEnabled = YES;
    NSInteger randomIdx = arc4random_uniform((u_int32_t)list.count);
    [[JTAudioPlayer sharedPlayer] playTracks:list startingAtIndex:randomIdx];
}

- (void)downloadAllTapped {
    if ([JTSettings sharedSettings].offlineMode || self.tracks.count == 0) return;
    [[JTDownloadManager sharedManager] downloadTracks:self.tracks];
    [JTUIHelpers showAlertWithTitle:@"Downloads Queued"
                            message:[NSString stringWithFormat:@"Downloading %lu track(s) for offline playback.", (unsigned long)self.tracks.count]];
}

- (void)renamePlaylistTapped {
    self.activeAlertMode = 3;
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Rename Playlist"
                                                    message:@"Enter a new playlist name:"
                                                   delegate:self
                                          cancelButtonTitle:@"Cancel"
                                          otherButtonTitles:@"Save", nil];
    alert.alertViewStyle = UIAlertViewStylePlainTextInput;
    [alert textFieldAtIndex:0].text = self.title;
    [alert show];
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

    JTTrack *track = self.tracks[indexPath.row];
    JTDownloadManager *dm = [JTDownloadManager sharedManager];
    BOOL isDownloaded = [dm isTrackDownloaded:track.itemId];
    BOOL isDownloading = [dm isTrackDownloading:track.itemId];
    BOOL isOffline = [JTSettings sharedSettings].offlineMode;
    BOOL available = !isOffline || isDownloaded;
    BOOL isFav = track.isFavorite || [[JTJellyfinClient sharedClient] isLocalFavoriteItemId:track.itemId];

    [JTUIHelpers styleCell:cell enabled:available];

    NSString *status = @"";
    if (isDownloaded) {
        status = @" • Offline";
    } else if (isDownloading) {
        NSInteger pct = (NSInteger)roundf([dm progressForTrackId:track.itemId] * 100.0f);
        status = [NSString stringWithFormat:@" • Downloading %ld%%", (long)pct];
    } else if (isOffline) {
        status = @" • Offline Unavailable";
    }

    NSString *favPrefix = isFav ? @"★ " : @"";
    cell.textLabel.text = track.trackNumber > 0
        ? [NSString stringWithFormat:@"%@%ld. %@", favPrefix, (long)track.trackNumber, track.title]
        : [NSString stringWithFormat:@"%@%@", favPrefix, track.title];
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ • %@%@", track.artist, [track formattedDuration], status];

    UIButton *moreBtn = [UIButton buttonWithType:UIButtonTypeDetailDisclosure];
    moreBtn.tag = indexPath.row;
    moreBtn.enabled = available;
    moreBtn.alpha = available ? 1.0 : 0.35;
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
    if (self.sourceType == JTTrackListSourceLocalPlaylist) return YES;
    if (self.sourceType == JTTrackListSourcePlaylist && ![JTSettings sharedSettings].offlineMode) return YES;
    return NO;
}

- (BOOL)tableView:(UITableView *)tableView canMoveRowAtIndexPath:(NSIndexPath *)indexPath {
    return [self tableView:tableView canEditRowAtIndexPath:indexPath];
}

- (void)tableView:(UITableView *)tableView moveRowAtIndexPath:(NSIndexPath *)sourceIndexPath toIndexPath:(NSIndexPath *)destinationIndexPath {
    if (sourceIndexPath.row == destinationIndexPath.row) return;
    JTTrack *moved = self.tracks[sourceIndexPath.row];
    [self.tracks removeObjectAtIndex:sourceIndexPath.row];
    [self.tracks insertObject:moved atIndex:destinationIndexPath.row];

    if (self.sourceType == JTTrackListSourceLocalPlaylist) {
        [[JTJellyfinClient sharedClient] moveTrackFromIndex:sourceIndexPath.row
                                                    toIndex:destinationIndexPath.row
                                          inLocalPlaylistId:self.itemId];
    } else if (self.sourceType == JTTrackListSourcePlaylist) {
        NSString *entryId = moved.playlistItemId.length > 0 ? moved.playlistItemId : moved.itemId;
        [[JTJellyfinClient sharedClient] movePlaylistItemId:entryId
                                               inPlaylistId:self.itemId
                                                    toIndex:destinationIndexPath.row
                                                 completion:^(BOOL success, NSError *error) {
            if (!success && error) {
                [JTUIHelpers showAlertWithTitle:@"Error" message:error.localizedDescription];
            }
        }];
    }
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle != UITableViewCellEditingStyleDelete) return;

    if (self.sourceType == JTTrackListSourceLocalPlaylist) {
        [[JTJellyfinClient sharedClient] removeTrackAtIndex:indexPath.row fromLocalPlaylistId:self.itemId];
        [self.tracks removeObjectAtIndex:indexPath.row];
        [tableView deleteRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationAutomatic];
    } else if (self.sourceType == JTTrackListSourcePlaylist) {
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

#pragma mark - Track Actions (Play Next, Queue, Favorite, Playlist, Download)

- (void)moreTapped:(UIButton *)sender {
    if (sender.tag < 0 || sender.tag >= (NSInteger)self.tracks.count) return;
    self.selectedTrackForAction = self.tracks[sender.tag];

    BOOL isOffline = [JTSettings sharedSettings].offlineMode;
    BOOL isDownloaded = [[JTDownloadManager sharedManager] isTrackDownloaded:self.selectedTrackForAction.itemId];
    if (isOffline && !isDownloaded) return;

    BOOL isFav = self.selectedTrackForAction.isFavorite || [[JTJellyfinClient sharedClient] isLocalFavoriteItemId:self.selectedTrackForAction.itemId];
    NSString *favTitle = isFav ? @"Remove from Favorites" : @"Add to Favorites";
    NSString *dlTitle = isDownloaded ? @"Delete Download" : @"Download for Offline";

    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:self.selectedTrackForAction.title
                                                       delegate:self
                                              cancelButtonTitle:nil
                                         destructiveButtonTitle:nil
                                              otherButtonTitles:@"Play Next", @"Add to Queue", favTitle, @"Add to Playlist...", nil];
    if (!isOffline || isDownloaded) {
        [sheet addButtonWithTitle:dlTitle];
    }
    sheet.cancelButtonIndex = [sheet addButtonWithTitle:@"Cancel"];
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
            BOOL newFav = !(track.isFavorite || [[JTJellyfinClient sharedClient] isLocalFavoriteItemId:track.itemId]);
            track.isFavorite = newFav;
            [self.tableView reloadData];
            __weak typeof(self) weakSelf = self;
            [[JTJellyfinClient sharedClient] setFavorite:newFav forItemId:track.itemId completion:^(BOOL success, NSError *error) {
                [weakSelf.tableView reloadData];
            }];
        } else if (buttonIndex == 3) {
            [self promptAddToPlaylistForTrack:track];
        } else if (buttonIndex == 4) {
            JTDownloadManager *dm = [JTDownloadManager sharedManager];
            if ([dm isTrackDownloaded:track.itemId]) {
                [dm deleteDownloadForTrackId:track.itemId];
            } else if (![JTSettings sharedSettings].offlineMode) {
                [dm downloadTrack:track];
            }
        }
    } else if (actionSheet.tag == 2) {
        if (buttonIndex == 0) {
            self.activeAlertMode = 1;
            UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"New Local Playlist"
                                                            message:@"Enter local playlist name:"
                                                           delegate:self
                                                  cancelButtonTitle:@"Cancel"
                                                  otherButtonTitles:@"Create", nil];
            alert.alertViewStyle = UIAlertViewStylePlainTextInput;
            [alert show];
        } else if (buttonIndex == 1 && ![JTSettings sharedSettings].offlineMode) {
            self.activeAlertMode = 2;
            UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"New Server Playlist"
                                                            message:@"Enter server playlist name:"
                                                           delegate:self
                                                  cancelButtonTitle:@"Cancel"
                                                  otherButtonTitles:@"Create", nil];
            alert.alertViewStyle = UIAlertViewStylePlainTextInput;
            [alert show];
        } else {
            NSInteger offset = [JTSettings sharedSettings].offlineMode ? 1 : 2;
            NSInteger plIndex = buttonIndex - offset;
            if (plIndex >= 0 && plIndex < (NSInteger)self.availablePlaylists.count) {
                JTPlaylist *pl = self.availablePlaylists[plIndex];
                if (pl.isLocal) {
                    [[JTJellyfinClient sharedClient] addTracks:@[self.selectedTrackForAction] toLocalPlaylistId:pl.itemId];
                    [JTUIHelpers showAlertWithTitle:@"Added" message:[NSString stringWithFormat:@"Added to local playlist \"%@\".", pl.name]];
                } else {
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
}

- (void)promptAddToPlaylistForTrack:(JTTrack *)track {
    BOOL isOffline = [JTSettings sharedSettings].offlineMode;
    NSArray *locals = [[JTJellyfinClient sharedClient] localPlaylists];

    if (isOffline) {
        self.availablePlaylists = locals;
        UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:@"Add to Local Playlist"
                                                           delegate:self
                                                  cancelButtonTitle:nil
                                             destructiveButtonTitle:nil
                                                  otherButtonTitles:@"+ New Local Playlist...", nil];
        for (JTPlaylist *pl in self.availablePlaylists) {
            [sheet addButtonWithTitle:[NSString stringWithFormat:@"%@ (Local)", pl.name]];
        }
        sheet.cancelButtonIndex = [sheet addButtonWithTitle:@"Cancel"];
        sheet.tag = 2;
        [sheet showInView:self.view];
        return;
    }

    __weak typeof(self) weakSelf = self;
    [[JTJellyfinClient sharedClient] fetchPlaylistsWithCompletion:^(NSArray *playlists, NSError *error) {
        NSMutableArray *combined = [NSMutableArray arrayWithArray:locals];
        if (!error && playlists) {
            [combined addObjectsFromArray:playlists];
        }
        weakSelf.availablePlaylists = combined;
        UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:@"Add to Playlist"
                                                           delegate:weakSelf
                                                  cancelButtonTitle:nil
                                             destructiveButtonTitle:nil
                                                  otherButtonTitles:@"+ New Local Playlist...", @"+ New Server Playlist...", nil];
        for (JTPlaylist *pl in weakSelf.availablePlaylists) {
            NSString *label = pl.isLocal ? [NSString stringWithFormat:@"%@ (Local)", pl.name] : pl.name;
            [sheet addButtonWithTitle:label];
        }
        sheet.cancelButtonIndex = [sheet addButtonWithTitle:@"Cancel"];
        sheet.tag = 2;
        [sheet showInView:weakSelf.view];
    }];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == alertView.cancelButtonIndex) return;
    NSString *name = [[alertView textFieldAtIndex:0].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (name.length == 0) return;

    if (self.activeAlertMode == 3) {
        if (self.sourceType == JTTrackListSourceLocalPlaylist) {
            [[JTJellyfinClient sharedClient] renameLocalPlaylistId:self.itemId newName:name];
            self.title = name;
        } else if (self.sourceType == JTTrackListSourcePlaylist) {
            __weak typeof(self) weakSelf = self;
            [[JTJellyfinClient sharedClient] renamePlaylistId:self.itemId newName:name completion:^(BOOL success, NSError *error) {
                if (success) {
                    weakSelf.title = name;
                } else {
                    [JTUIHelpers showAlertWithTitle:@"Error" message:error.localizedDescription ?: @"Failed to rename playlist."];
                }
            }];
        }
        return;
    }

    if (!self.selectedTrackForAction) return;
    if (self.activeAlertMode == 1) {
        [[JTJellyfinClient sharedClient] createLocalPlaylistWithName:name tracks:@[self.selectedTrackForAction]];
        [JTUIHelpers showAlertWithTitle:@"Local Playlist Created" message:[NSString stringWithFormat:@"Created \"%@\".", name]];
    } else if (self.activeAlertMode == 2) {
        [[JTJellyfinClient sharedClient] createPlaylistWithName:name
                                                       isPublic:NO
                                                       trackIds:@[self.selectedTrackForAction.itemId]
                                                     completion:^(JTPlaylist *playlist, NSError *error) {
            if (error) {
                [JTUIHelpers showAlertWithTitle:@"Error" message:error.localizedDescription];
            } else {
                [JTUIHelpers showAlertWithTitle:@"Playlist Created" message:[NSString stringWithFormat:@"Created \"%@\".", name]];
            }
        }];
    }
}

@end
