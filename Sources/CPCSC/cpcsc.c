#include "cpcsc.h"

#include <string.h>

#ifdef __APPLE__
#include <PCSC/winscard.h>
#include <PCSC/wintypes.h>
#else
#include <winscard.h>
#endif

// Some systems report status codes as signed values, normalize them.
static int64_t status(LONG rv) { return (int64_t)(uint32_t)rv; }

static int no_readers(LONG rv) {
    return (uint32_t)rv == (uint32_t)SCARD_E_NO_READERS_AVAILABLE;
}

int64_t cpcsc_readers(char *names, uint32_t *length) {
    uint32_t capacity = *length;
    *length = 0;
    if (capacity < 2) return status(SCARD_E_INSUFFICIENT_BUFFER);
    memset(names, 0, capacity);

    SCARDCONTEXT context;
    LONG rv = SCardEstablishContext(SCARD_SCOPE_SYSTEM, NULL, NULL, &context);
    if (rv != SCARD_S_SUCCESS) return status(rv);

    DWORD size = capacity;
    rv = SCardListReaders(context, NULL, names, &size);
    SCardReleaseContext(context);
    if (no_readers(rv)) return 0;
    if (rv == SCARD_S_SUCCESS) *length = (uint32_t)size;
    return status(rv);
}

int64_t cpcsc_card_present(const char *reader, int *present) {
    *present = 0;
    SCARDCONTEXT context;
    LONG rv = SCardEstablishContext(SCARD_SCOPE_SYSTEM, NULL, NULL, &context);
    if (rv != SCARD_S_SUCCESS) return status(rv);

    SCARD_READERSTATE state;
    memset(&state, 0, sizeof state);
    state.szReader = reader;
    state.dwCurrentState = SCARD_STATE_UNAWARE;
    rv = SCardGetStatusChange(context, 0, &state, 1);
    SCardReleaseContext(context);
    if (rv != SCARD_S_SUCCESS) return status(rv);
    *present = (state.dwEventState & SCARD_STATE_PRESENT) ? 1 : 0;
    return 0;
}

int64_t cpcsc_open(const char *reader, cpcsc_card *card) {
    memset(card, 0, sizeof *card);
    SCARDCONTEXT context;
    LONG rv = SCardEstablishContext(SCARD_SCOPE_SYSTEM, NULL, NULL, &context);
    if (rv != SCARD_S_SUCCESS) return status(rv);

    SCARDHANDLE handle;
    DWORD protocol = 0;
    rv = SCardConnect(context, reader, SCARD_SHARE_SHARED,
                      SCARD_PROTOCOL_T0 | SCARD_PROTOCOL_T1, &handle, &protocol);
    if (rv != SCARD_S_SUCCESS) {
        SCardReleaseContext(context);
        return status(rv);
    }
    rv = SCardBeginTransaction(handle);
    if (rv != SCARD_S_SUCCESS) {
        SCardDisconnect(handle, SCARD_LEAVE_CARD);
        SCardReleaseContext(context);
        return status(rv);
    }
    card->context = (int64_t)context;
    card->card = (int64_t)handle;
    card->protocol = (uint32_t)protocol;
    return 0;
}

int64_t cpcsc_transmit(const cpcsc_card *card, const uint8_t *command, uint32_t commandLength,
                       uint8_t *response, uint32_t *responseLength) {
    DWORD size = *responseLength;
    const SCARD_IO_REQUEST *pci = card->protocol == SCARD_PROTOCOL_T0 ? SCARD_PCI_T0 : SCARD_PCI_T1;
    LONG rv = SCardTransmit((SCARDHANDLE)card->card, pci, command, commandLength, NULL, response, &size);
    *responseLength = rv == SCARD_S_SUCCESS ? (uint32_t)size : 0;
    return status(rv);
}

void cpcsc_close(cpcsc_card *card) {
    if (card->context == 0 && card->card == 0) return;
    SCardEndTransaction((SCARDHANDLE)card->card, SCARD_LEAVE_CARD);
    SCardDisconnect((SCARDHANDLE)card->card, SCARD_LEAVE_CARD);
    SCardReleaseContext((SCARDCONTEXT)card->context);
    memset(card, 0, sizeof *card);
}
