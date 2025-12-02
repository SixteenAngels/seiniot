#ifndef STREAMING_TASK_H
#define STREAMING_TASK_H

#include <stdbool.h>

/**
 * @brief Start streaming task (real-time FFT processing)
 */
void streaming_task_start(void);

/**
 * @brief Stop streaming task
 */
void streaming_task_stop(void);

/**
 * @brief Check if streaming is active
 * @return true if streaming
 */
bool streaming_task_is_active(void);

#endif // STREAMING_TASK_H

