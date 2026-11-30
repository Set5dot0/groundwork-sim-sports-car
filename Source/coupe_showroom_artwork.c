#include <stddef.h>
#include <stdint.h>

#define WIN __attribute__((ms_abi))
#define PRIVATE __attribute__((visibility("hidden")))

typedef struct {
    uint64_t bytes;
    uint64_t *strong_reference;
    uint64_t tail;
} ImageHandle;

typedef struct {
    size_t capacity;
    const char *data;
    size_t length;
} BorrowedGameString;

_Static_assert(sizeof(ImageHandle) == 24, "native Image handle stride");
_Static_assert(offsetof(ImageHandle, strong_reference) == 8, "native Image Arc pointer");

extern void WIN PRIVATE coupe_load_ui_image(ImageHandle *result, const void *server,
                                            BorrowedGameString *asset_path);
extern void WIN PRIVATE coupe_drop_ui_arc(uint64_t **reference);

static uint8_t in_use;
static const void *asset_server;
static ImageHandle orange_card;

static void lock(void)
{
    while (__atomic_test_and_set(&in_use, __ATOMIC_ACQUIRE))
        __asm__ volatile ("pause");
}

static void release(void)
{
    __atomic_clear(&in_use, __ATOMIC_RELEASE);
}

static int has_strong_image(const ImageHandle *handle)
{
    return (handle->bytes & 0xff) == 0 && handle->strong_reference;
}

void WIN PRIVATE coupe_preload_card(const void *server)
{
    if (!server) return;
    lock();
    if (asset_server != server) {
        if (has_strong_image(&orange_card) &&
            __atomic_fetch_sub(orange_card.strong_reference, 1, __ATOMIC_ACQ_REL) == 1)
            coupe_drop_ui_arc(&orange_card.strong_reference);
        static const char path[] = "ui/store-cards/orange-road-coupe.png";
        BorrowedGameString name = {0, path, sizeof path - 1};
        orange_card.bytes = 0;
        orange_card.strong_reference = NULL;
        orange_card.tail = 0;
        coupe_load_ui_image(&orange_card, server, &name);
        asset_server = server;
    }
    release();
}

int WIN PRIVATE coupe_clone_card(ImageHandle *output)
{
    lock();
    int loaded = has_strong_image(&orange_card);
    if (loaded) {
        __atomic_fetch_add(orange_card.strong_reference, 1, __ATOMIC_RELAXED);
        output->bytes = orange_card.bytes;
        output->strong_reference = orange_card.strong_reference;
        output->tail = orange_card.tail;
    }
    release();
    return loaded;
}
