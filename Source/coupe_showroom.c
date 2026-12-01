#include <stddef.h>
#include <stdint.h>

#define WIN __attribute__((ms_abi))
#define PRIVATE __attribute__((visibility("hidden")))

typedef struct {
    const char *class_name;
    size_t class_name_length;
    const char *description;
    size_t description_length;
    int64_t price;
    uint32_t power_kw;
    uint32_t fuel_lph;
    uint32_t mass_kg;
    uint8_t group;
    uint8_t subtype;
    uint16_t options;
} StoreRow;

typedef struct {
    size_t capacity;
    const StoreRow **items;
    size_t length;
} RowVector;

_Static_assert(sizeof(StoreRow) == 0x38, "native descriptor stride");
_Static_assert(offsetof(StoreRow, price) == 0x20, "native dealer price");
_Static_assert(offsetof(StoreRow, group) == 0x34, "native group");
_Static_assert(offsetof(StoreRow, subtype) == 0x35, "native subtype");

extern uint32_t coupe_showroom_paid PRIVATE;
extern void WIN PRIVATE coupe_showroom_reserve(RowVector *vector, size_t length,
                                               size_t additional, size_t alignment, size_t width);

PRIVATE StoreRow coupe_showroom_row;
static uint8_t configured;

PRIVATE const StoreRow *WIN coupe_showroom_descriptor(void)
{
    if (__atomic_load_n(&configured, __ATOMIC_ACQUIRE) != 2) {
        uint8_t expected = 0;
        if (__atomic_compare_exchange_n(&configured, &expected, 1, 0,
                                         __ATOMIC_ACQ_REL, __ATOMIC_ACQUIRE)) {
            static const char category[] = "ROAD COUPE";
            static const char purchase[] = "Two-seat V10 road coupe with a tuned road suspension. Delivered to an open equipment bay.";
            static const char preview[] = "Two-seat V10 road coupe.";
            const int paid = coupe_showroom_paid != 0;
            coupe_showroom_row.class_name = category;
            coupe_showroom_row.class_name_length = sizeof category - 1;
            coupe_showroom_row.description = paid ? purchase : preview;
            coupe_showroom_row.description_length = paid ? sizeof purchase - 1 : sizeof preview - 1;
            coupe_showroom_row.price = paid ? 1000000 : 0;
            coupe_showroom_row.power_kw = 412;
            coupe_showroom_row.fuel_lph = 0;
            coupe_showroom_row.mass_kg = 1950;
            coupe_showroom_row.group = 0;
            coupe_showroom_row.subtype = 2;
            coupe_showroom_row.options = 0;
            __atomic_store_n(&configured, 2, __ATOMIC_RELEASE);
        } else {
            while (__atomic_load_n(&configured, __ATOMIC_ACQUIRE) != 2)
                __asm__ volatile ("pause");
        }
    }
    return &coupe_showroom_row;
}

size_t WIN PRIVATE coupe_showroom_append(RowVector *vector)
{
    const StoreRow *row = coupe_showroom_descriptor();
    for (size_t i=0; i < vector->length; ++i)
        if (vector->items[i] == row)
            return vector->length;
    if (vector->length == vector->capacity)
        coupe_showroom_reserve(vector, vector->length, 1, _Alignof(void *), sizeof(void *));
    vector->items[vector->length++] = row;
    return vector->length;
}
