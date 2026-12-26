// Writes the GPU time of every Metal command buffer of the app that loads this library.
//
// Godot's Metal driver has no GPU time stamps (4.7.2 fills them with zeros), and Metal's
// performance HUD shows twice the real time with Godot. Metal itself knows when the GPU
// started and ended each command buffer, so this library asks it. tools/measure.sh builds
// the library and loads it with DYLD_INSERT_LIBRARIES; the app itself does not contain it.
//
// Each line of the file named by FRAME_GPU_LOG holds three times in seconds:
//   <Unix time of the commit> <start on the GPU> <end on the GPU>
// The two GPU times share a clock of their own.
//
// Each line of the file named by FRAME_SHOWN_LOG holds the Unix time in seconds at which a
// picture appeared on the screen. A picture that never appeared has no line.
//
// Each line of the file named by FRAME_USE_LOG, two per second, holds three times in seconds:
//   <Unix time> <time the GPU worked for this app> <time it worked for all other programs>
// The last two are counted from the start of the app. They are the sums that macOS keeps for
// every program, which the command "ioreg -c AGXDeviceUserClient" shows as accumulatedGPUTime.

#import <IOKit/IOKitLib.h>
#import <Metal/Metal.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#include <pthread.h>
#include <stdio.h>
#include <sys/time.h>

static FILE *output;
static FILE *shown;
static IMP original_commit;
static IMP original_next_drawable;
static pthread_mutex_t output_lock = PTHREAD_MUTEX_INITIALIZER;

static FILE *use;
static dispatch_source_t use_timer;

static double unix_time(void) {
	struct timeval now;
	gettimeofday(&now, NULL);
	return now.tv_sec + now.tv_usec / 1e6;
}

static void commit_and_record(id self, SEL command) {
	double committed = unix_time();
	[(id<MTLCommandBuffer>)self addCompletedHandler:^(id<MTLCommandBuffer> buffer) {
		pthread_mutex_lock(&output_lock);
		fprintf(output, "%.6f %.6f %.6f\n", committed, buffer.GPUStartTime, buffer.GPUEndTime);
		pthread_mutex_unlock(&output_lock);
	}];
	((void (*)(id, SEL))original_commit)(self, command);
}

static id next_drawable_and_record(id self, SEL command) {
	id<MTLDrawable> drawable = ((id(*)(id, SEL))original_next_drawable)(self, command);
	[drawable addPresentedHandler:^(id<MTLDrawable> picture) {
		if (picture.presentedTime > 0.0) {
			pthread_mutex_lock(&output_lock);
			fprintf(shown, "%.6f\n", unix_time() - (CACurrentMediaTime() - picture.presentedTime));
			pthread_mutex_unlock(&output_lock);
		}
	}];
	return drawable;
}

static FILE *open_log(const char *variable) {
	const char *path = getenv(variable);
	FILE *file = path != NULL && path[0] != 0 ? fopen(path, "w") : NULL;
	if (file != NULL) {
		setvbuf(file, NULL, _IOLBF, 0);
	}
	return file;
}

static void install_shown(void) {
	shown = open_log("FRAME_SHOWN_LOG");
	Method next = class_getInstanceMethod([CAMetalLayer class], @selector(nextDrawable));
	if (shown != NULL && next != NULL) {
		original_next_drawable = method_setImplementation(next, (IMP)next_drawable_and_record);
	}
}

// Nanoseconds of the GPU for one program, or for one of its connections to the driver.
static double used_by(io_registry_entry_t client) {
	NSArray *queues = CFBridgingRelease(
		IORegistryEntryCreateCFProperty(client, CFSTR("AppUsage"), kCFAllocatorDefault, 0));
	double sum = 0.0;
	if ([queues isKindOfClass:[NSArray class]]) {
		for (NSDictionary *queue in queues) {
			sum += [queue[@"accumulatedGPUTime"] doubleValue];
		}
	}
	return sum;
}

static BOOL is_own(io_registry_entry_t client) {
	NSString *creator = CFBridgingRelease(IORegistryEntryCreateCFProperty(
		client, CFSTR("IOUserClientCreator"), kCFAllocatorDefault, 0));
	return [creator hasPrefix:[NSString stringWithFormat:@"pid %d,", getpid()]];
}

// Adds what every connection has used since it was last seen. One that is new since the first
// time counts from zero. What a program used just before it ended is lost.
static void record_use(NSMutableDictionary<NSNumber *, NSNumber *> *seen, double *own, double *others) {
	BOOL is_first = seen.count == 0;
	io_iterator_t gpus = 0;
	if (IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &gpus) != KERN_SUCCESS) {
		return;
	}
	for (io_service_t gpu; (gpu = IOIteratorNext(gpus)); IOObjectRelease(gpu)) {
		io_iterator_t clients = 0;
		if (IORegistryEntryGetChildIterator(gpu, kIOServicePlane, &clients) != KERN_SUCCESS) {
			continue;
		}
		for (io_registry_entry_t client; (client = IOIteratorNext(clients)); IOObjectRelease(client)) {
			double sum = used_by(client);
			uint64_t number = 0;
			IORegistryEntryGetRegistryEntryID(client, &number);
			double before = is_first ? sum : [seen[@(number)] doubleValue];
			seen[@(number)] = @(sum);
			*(is_own(client) ? own : others) += MAX(sum - before, 0.0) / 1e9;
		}
		IOObjectRelease(clients);
	}
	IOObjectRelease(gpus);
	fprintf(use, "%.6f %.6f %.6f\n", unix_time(), *own, *others);
}

static void install_use(void) {
	use = open_log("FRAME_USE_LOG");
	if (use == NULL) {
		return;
	}
	NSMutableDictionary<NSNumber *, NSNumber *> *seen = [NSMutableDictionary dictionary];
	__block double own = 0.0;
	__block double others = 0.0;
	dispatch_queue_t queue = dispatch_queue_create("frame_use", dispatch_queue_attr_make_with_qos_class(
		DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0));
	use_timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, queue);
	dispatch_source_set_timer(use_timer, DISPATCH_TIME_NOW, NSEC_PER_SEC / 2, NSEC_PER_SEC / 100);
	dispatch_source_set_event_handler(use_timer, ^{
		@autoreleasepool {
			record_use(seen, &own, &others);
		}
	});
	dispatch_resume(use_timer);
}

__attribute__((constructor)) static void install(void) {
	install_shown();
	install_use();
	output = open_log("FRAME_GPU_LOG");
	if (output == NULL) {
		return;
	}
	// The class of command buffers belongs to the graphics driver and has no public name.
	id<MTLCommandBuffer> sample = [[MTLCreateSystemDefaultDevice() newCommandQueue] commandBuffer];
	Method commit = class_getInstanceMethod(object_getClass(sample), @selector(commit));
	if (commit != NULL) {
		original_commit = method_setImplementation(commit, (IMP)commit_and_record);
	}
}
