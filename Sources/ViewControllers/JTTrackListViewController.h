#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, JTTrackListSourceType) {
    JTTrackListSourceAlbum = 0,
    JTTrackListSourceArtist = 1,
    JTTrackListSourcePlaylist = 2,
    JTTrackListSourceLocalPlaylist = 3
};

@interface JTTrackListViewController : UITableViewController

- (instancetype)initWithSourceType:(JTTrackListSourceType)sourceType
                            itemId:(NSString *)itemId
                             title:(NSString *)title;

@end
