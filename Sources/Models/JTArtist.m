#import "JTArtist.h"

@implementation JTArtist

+ (instancetype)artistFromJSON:(NSDictionary *)json {
    if (![json isKindOfClass:[NSDictionary class]]) {
        return nil;
    }

    JTArtist *artist = [[JTArtist alloc] init];
    artist.itemId = [json[@"Id"] isKindOfClass:[NSString class]] ? json[@"Id"] : @"";
    artist.name = [json[@"Name"] isKindOfClass:[NSString class]] ? json[@"Name"] : @"Unknown Artist";

    NSDictionary *imageTags = json[@"ImageTags"];
    if ([imageTags isKindOfClass:[NSDictionary class]] && [imageTags[@"Primary"] isKindOfClass:[NSString class]]) {
        artist.imageTag = imageTags[@"Primary"];
    }

    return artist;
}

@end
