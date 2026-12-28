#import "JTAlbum.h"

@implementation JTAlbum

+ (instancetype)albumFromJSON:(NSDictionary *)json {

    if (![json isKindOfClass:[NSDictionary class]]) {
        return nil;
    }

    JTAlbum *album = [[JTAlbum alloc] init];
    album.itemId = [json[@"Id"] isKindOfClass:[NSString class]] ? json[@"Id"] : @"";
    album.name = [json[@"Name"] isKindOfClass:[NSString class]] ? json[@"Name"] : @"Unknown Album";

    if ([json[@"AlbumArtist"] isKindOfClass:[NSString class]] && [json[@"AlbumArtist"] length] > 0) {
        album.artist = json[@"AlbumArtist"];
    } else if ([json[@"Artists"] isKindOfClass:[NSArray class]] && [json[@"Artists"] count] > 0) {
        album.artist = [json[@"Artists"] componentsJoinedByString:@", "];
    } else {
        album.artist = @"Unknown Artist";
    }

    if ([json[@"ProductionYear"] respondsToSelector:@selector(integerValue)]) {
        album.year = [json[@"ProductionYear"] integerValue];
    }

    NSDictionary *imageTags = json[@"ImageTags"];
    if ([imageTags isKindOfClass:[NSDictionary class]] && [imageTags[@"Primary"] isKindOfClass:[NSString class]]) {
        album.imageTag = imageTags[@"Primary"];
    }

    NSDictionary *userData = json[@"UserData"];
    if ([userData isKindOfClass:[NSDictionary class]] && [userData[@"IsFavorite"] respondsToSelector:@selector(boolValue)]) {
        album.isFavorite = [userData[@"IsFavorite"] boolValue];
    }

    return album;
}

@end
