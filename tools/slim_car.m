// slim_car <Assets.car> [icon to leave whole]
//
// Xcode draws every Icon Composer icon into pictures of 1024 pixels, for systems before iOS 26: about 5 MB an icon,
// and no setting turns it off. The app needs iOS 26, which draws icons from their layers, so the pictures are removed.
// This is done the way Apple's own assetutil thins a catalog, with the classes of CoreUI.
#import <Foundation/Foundation.h>
#import <dlfcn.h>

typedef struct { uint16_t name, value; } Token;
typedef struct { uint32_t tag, version, count, names[]; } Format;

@interface NSObject (CoreUI)
- (instancetype)initWithPath:(NSString *)path forWriting:(BOOL)writing;
- (const Format *)keyFormat;
- (void)enumerateKeysAndObjectsUsingBlock:(void (^)(const Token *key, NSData *asset))block;
- (void)removeAssetForKey:(NSData *)key;
- (BOOL)writeToDiskAndCompact:(BOOL)compact;
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc < 2) { fprintf(stderr, "slim_car <Assets.car> [icon to leave whole]\n"); return 2; }
		NSBundle *coreUI = [NSBundle bundleWithPath:@"/System/Library/PrivateFrameworks/CoreUI.framework"];
		if (![coreUI load]) { fprintf(stderr, "no CoreUI\n"); return 1; }
		Class storage = NSClassFromString(@"CUIMutableCommonAssetStorage");
		id car = [[storage alloc] initWithPath:@(argv[1]) forWriting:YES];
		// a key as the file keeps it: the values alone, in the order of the catalog's format
		void (*fill)(uint16_t *, const Token *, const Format *) = dlsym(RTLD_DEFAULT, "CUIFillCARKeyArrayForRenditionKey");
		if (!fill) { fprintf(stderr, "CoreUI has changed\n"); return 1; }
		if (!car) { fprintf(stderr, "not a catalog: %s\n", argv[1]); return 1; }
		NSString *whole = argc > 2 ? @(argv[2]) : nil;
		NSMutableArray<NSData *> *found = [NSMutableArray array];
		__block NSUInteger bytes = 0;
		[car enumerateKeysAndObjectsUsingBlock:^(const Token *key, NSData *asset) {
			// a rendition starts with 'ISTC': its size in pixels is at 12 and 16, its name at 40
			if (asset.length < 184 || memcmp(asset.bytes, "ISTC", 4)) return;
			const uint32_t *head = asset.bytes;
			// the layers of an icon are 1024 wide too, and are a list of a few hundred bytes
			if (head[3] != 1024 || head[4] != 1024 || asset.length < 4096) return;
			if (whole && [@((const char *)asset.bytes + 40) hasPrefix:whole]) return;
			NSMutableData *kept = [NSMutableData dataWithLength:[car keyFormat]->count * sizeof(uint16_t)];
			fill(kept.mutableBytes, key, [car keyFormat]);
			[found addObject:kept];
			bytes += asset.length;
		}];
		for (NSData *key in found) [car removeAssetForKey:key];
		if (![car writeToDiskAndCompact:YES]) { fprintf(stderr, "could not write\n"); return 1; }
		printf("%lu pictures removed, %lu KB\n", (unsigned long)found.count, (unsigned long)bytes / 1024);
	}
	return 0;
}
