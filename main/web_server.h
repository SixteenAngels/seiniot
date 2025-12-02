#ifndef WEB_SERVER_H
#define WEB_SERVER_H

#include <stdint.h>
#include <stddef.h>

/**
 * @brief Start web server (HTTP + WebSocket)
 */
void web_server_start(void);

/**
 * @brief Broadcast data to all WebSocket clients
 * @param type Data type (e.g., "fft", "status")
 * @param data Data buffer
 * @param len Data length
 */
void websocket_broadcast_data(const char *type, const uint8_t *data, size_t len);

/**
 * @brief Broadcast status update to all WebSocket clients
 */
void websocket_broadcast_status(void);

#endif // WEB_SERVER_H

