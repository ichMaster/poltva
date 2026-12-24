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

__attribute__((constructor)) static void install(void) {
	install_shown();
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
