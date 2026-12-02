/* Add wheel-mounted brake meshes to native suspension joints with wheel roll disabled. */
#include <stddef.h>
#include <stdint.h>

#define NATIVE __attribute__((ms_abi))
#define HIDDEN __attribute__((visibility("hidden")))

typedef struct {
    size_t capacity;
    unsigned char *bytes;
    size_t length;
} CommandQueue;

typedef struct {
    void (*apply)(void);
    unsigned char local_transform[48];
    uint64_t parent;
    unsigned char options[24];
    uintptr_t mesh;
    unsigned char reserved[8];
} MeshCommand;

_Static_assert(sizeof(MeshCommand) == 0x68, "native mesh command size");
_Static_assert(offsetof(MeshCommand, mesh) == 0x58, "native mesh handle");

extern HIDDEN NATIVE uint64_t coupe_native_spawn_wheel(
    void *commands, void *machine, const void *parent_pose, unsigned format,
    uint64_t joint, const char *label, size_t label_len, const void *centre);
extern HIDDEN NATIVE void coupe_native_grow_queue(CommandQueue *queue,
    size_t length, size_t extra, size_t alignment, size_t element_size);
extern HIDDEN void coupe_native_mesh_command(void);
extern HIDDEN const unsigned char coupe_native_mesh_transform[48];

enum {
    WHEEL_JOINT = 0x17,
    WHEEL_FORMAT = 0x0b,
};

static uintptr_t read_handle(const unsigned char *p)
{
    uintptr_t value;
    __builtin_memcpy(&value, p, sizeof value);
    return value;
}

static unsigned read_halfword(const unsigned char *p)
{
    uint16_t value;
    __builtin_memcpy(&value, p, sizeof value);
    return value;
}

static int compare_name(const char *a, size_t a_len, const char *b, size_t b_len)
{
    size_t count = a_len < b_len ? a_len : b_len;
    for (size_t i = 0; i < count; ++i) {
        if (a[i] != b[i])
            return (unsigned char)a[i] - (unsigned char)b[i];
    }
    return (a_len > b_len) - (a_len < b_len);
}

/* Search the loaded model's name map using the same keys and value slots as
   the pickup wheel builder. The height is the number of internal levels. */
static uintptr_t named_mesh(const unsigned char *node, size_t height,
                            const char *name, size_t length)
{
    while (node) {
        unsigned count = read_halfword(node + 0x16a);
        unsigned index = 0;
        for (; index < count; ++index) {
            const unsigned char *entry = node + 0x08 + index * 0x18;
            const char *other = (const char *)read_handle(entry + 0x08);
            size_t other_len = read_handle(entry + 0x10);
            int order = compare_name(name, length, other, other_len);
            if (order == 0)
                return read_handle(node + 0x110 + 8 * index);
            if (order < 0)
                break;
        }
        if (height == 0)
            break;
        node = (const unsigned char *)read_handle(node + 0x170 + 8 * index);
        --height;
    }
    return 0;
}

HIDDEN NATIVE void coupe_spawn_caliper(const unsigned char *frame)
{
    /* Order follows the four native PU-44 wheel descriptors. */
    static const char calipers[][sizeof("OrangeCoupeCaliperRightFront")] = {
        "OrangeCoupeCaliperLeftFront",
        "OrangeCoupeCaliperRightFront",
        "OrangeCoupeCaliperLeftRear",
        "OrangeCoupeCaliperRightRear",
    };
    static const char pivot_name[] = "orange_coupe_caliper_pivot";
    const size_t wheel = read_handle(frame + 0x9b0);
    if (wheel == 0 || wheel > sizeof calipers / sizeof calipers[0])
        return;

    const char *name = calipers[wheel - 1];
    size_t length = 0;
    while (name[length])
        ++length;
    const unsigned char *names = (const unsigned char *)read_handle(frame + 0x990);
    const size_t depth = read_handle(frame + 0x970);
    const uintptr_t mesh = named_mesh(names, depth, name, length);
    if (!mesh)
        return;

    CommandQueue *queue = (CommandQueue *)read_handle(frame + 0xa60);
    if (!queue)
        queue = (CommandQueue *)read_handle(frame + 0xa58);
    const unsigned char *wheel_part = frame + 0x380 + (wheel - 1) * 0x20;
    /* Byte 4 marks the caliper. Its stock siblings share steer, mirror,
       axle index and pivot offsets through the original wheel descriptor. */
    const uint64_t joint = WHEEL_JOINT | ((uint64_t)read_halfword(wheel_part + 0x10) << 8) |
                           ((uint64_t)wheel_part[0x12] << 24) | (UINT64_C(1) << 32);
    const uint64_t pivot = coupe_native_spawn_wheel(
        (void *)read_handle(frame + 0xa38), (void *)read_handle(frame + 0xa40),
        (const void *)read_handle(frame + 0xa28), WHEEL_FORMAT, joint,
        pivot_name, sizeof pivot_name - 1, wheel_part + 0x14);

    /* Use the same deferred mesh command as the original named wheel path.
       The joint, rather than the chassis, owns the caliper's local transform. */
    const size_t start = queue->length;
    if (queue->capacity - start < sizeof(MeshCommand))
        coupe_native_grow_queue(queue, start, sizeof(MeshCommand), 1, 1);
    MeshCommand draw = {
        .apply = coupe_native_mesh_command,
        .parent = pivot,
        .mesh = mesh,
    };
    __builtin_memcpy(draw.local_transform, coupe_native_mesh_transform, sizeof draw.local_transform);
    __builtin_memcpy(queue->bytes + start, &draw, sizeof draw);
    queue->length = start + sizeof draw;
}
