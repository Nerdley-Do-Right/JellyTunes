#import <Foundation/Foundation.h>
#import "JTTrack.h"
#import "JTAlbum.h"
#import "JTArtist.h"
#import "JTPlaylist.h"

extern NSString * const JTAuthSessionExpiredNotification;

@interface JTJellyfinClient : NSObject

+ (instancetype)sharedClient;

- (id)startDataRequest:(NSURLRequest *)request
            completion:(void (^)(NSData *data, NSURLResponse *response, NSError *error))completion;
- (void)cancelRequest:(id)requestToken;

#pragma mark - Authentication

- (void)authenticateWithServerURL:(NSString *)serverURL
                         username:(NSString *)username
                         password:(NSString *)password
                       completion:(void (^)(BOOL success, NSString *errorMessage))completion;

#pragma mark - Library & Search

- (void)fetchAlbumsWithSearch:(NSString *)searchTerm
                   completion:(void (^)(NSArray *albums, NSError *error))completion;

- (void)fetchArtistsWithSearch:(NSString *)searchTerm
                    completion:(void (^)(NSArray *artists, NSError *error))completion;

- (void)fetchAllTracksWithSearch:(NSString *)searchTerm
                           limit:(NSInteger)limit
                      completion:(void (^)(NSArray *tracks, NSError *error))completion;

- (void)fetchTracksForAlbumId:(NSString *)albumId
                   completion:(void (^)(NSArray *tracks, NSError *error))completion;

- (void)fetchTracksForArtistId:(NSString *)artistId
                    completion:(void (^)(NSArray *tracks, NSError *error))completion;

#pragma mark - Playlists & Offline Cache

- (void)fetchPlaylistsWithCompletion:(void (^)(NSArray *playlists, NSError *error))completion;
- (NSArray *)cachedPlaylists;

- (void)fetchTracksForPlaylistId:(NSString *)playlistId
                      completion:(void (^)(NSArray *tracks, NSError *error))completion;
- (NSArray *)cachedTracksForPlaylistId:(NSString *)playlistId;

- (void)createPlaylistWithName:(NSString *)name
                      trackIds:(NSArray *)trackIds
                    completion:(void (^)(JTPlaylist *playlist, NSError *error))completion;

- (void)createPlaylistWithName:(NSString *)name
                      isPublic:(BOOL)isPublic
                      trackIds:(NSArray *)trackIds
                    completion:(void (^)(JTPlaylist *playlist, NSError *error))completion;

- (void)renamePlaylistId:(NSString *)playlistId
                 newName:(NSString *)newName
              completion:(void (^)(BOOL success, NSError *error))completion;

- (void)addTrackIds:(NSArray *)trackIds
       toPlaylistId:(NSString *)playlistId
         completion:(void (^)(BOOL success, NSError *error))completion;

- (void)removeEntryIds:(NSArray *)entryIds
        fromPlaylistId:(NSString *)playlistId
            completion:(void (^)(BOOL success, NSError *error))completion;

- (void)movePlaylistItemId:(NSString *)playlistItemId
              inPlaylistId:(NSString *)playlistId
                   toIndex:(NSInteger)newIndex
                completion:(void (^)(BOOL success, NSError *error))completion;

#pragma mark - Local Playlists

- (NSArray *)localPlaylists;
- (JTPlaylist *)createLocalPlaylistWithName:(NSString *)name tracks:(NSArray *)tracks;
- (void)renameLocalPlaylistId:(NSString *)playlistId newName:(NSString *)newName;
- (void)deleteLocalPlaylistId:(NSString *)playlistId;
- (NSArray *)tracksForLocalPlaylistId:(NSString *)playlistId;
- (void)addTracks:(NSArray *)tracks toLocalPlaylistId:(NSString *)playlistId;
- (void)removeTrackAtIndex:(NSInteger)index fromLocalPlaylistId:(NSString *)playlistId;
- (void)moveTrackFromIndex:(NSInteger)fromIndex toIndex:(NSInteger)toIndex inLocalPlaylistId:(NSString *)playlistId;

#pragma mark - Favorites & Recommendations

- (void)setFavorite:(BOOL)favorite
          forItemId:(NSString *)itemId
         completion:(void (^)(BOOL success, NSError *error))completion;
- (BOOL)isLocalFavoriteItemId:(NSString *)itemId;
- (void)fetchFavoriteTracksWithCompletion:(void (^)(NSArray *tracks, NSError *error))completion;
- (void)fetchRecentlyPlayedTracksWithLimit:(NSInteger)limit completion:(void (^)(NSArray *tracks, NSError *error))completion;
- (void)fetchMostPlayedTracksWithLimit:(NSInteger)limit completion:(void (^)(NSArray *tracks, NSError *error))completion;
- (void)fetchLatestAlbumsWithLimit:(NSInteger)limit completion:(void (^)(NSArray *albums, NSError *error))completion;

#pragma mark - Reachability

- (BOOL)isServerReachable;
- (BOOL)detectAndUpdateOfflineMode;

#pragma mark - URL Builders & Storage Stats

- (NSURL *)streamURLForTrack:(JTTrack *)track;
- (NSURL *)downloadURLForTrack:(JTTrack *)track;
- (NSURL *)artworkURLForItemId:(NSString *)itemId maxWidth:(NSInteger)maxWidth;
- (NSString *)authorizationHeaderValue;

- (NSString *)formattedMetadataCacheSize;
- (void)clearMetadataCache;

@end
