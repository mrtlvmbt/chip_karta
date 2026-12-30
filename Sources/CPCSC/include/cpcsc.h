// A small wrapper over PC/SC that hides platform-specific integer types from Swift.
#ifndef CPCSC_H
#define CPCSC_H

#include <stdint.h>

typedef struct {
    int64_t context;
    int64_t card;
    uint32_t protocol;
} cpcsc_card;

// All functions return a PC/SC status code; 0 means success.

// Fills `names` with NUL-separated reader names, terminated by an empty name.
// `length` holds the buffer size on input and the used size on output.
// No readers is a success with an empty list.
int64_t cpcsc_readers(char *names, uint32_t *length);

// Sets `present` to 1 when a card is inserted in the reader.
int64_t cpcsc_card_present(const char *reader, int *present);

// Connects to the card and locks it until cpcsc_close.
int64_t cpcsc_open(const char *reader, cpcsc_card *card);

int64_t cpcsc_transmit(const cpcsc_card *card, const uint8_t *command, uint32_t commandLength,
                       uint8_t *response, uint32_t *responseLength);

void cpcsc_close(cpcsc_card *card);

#endif
