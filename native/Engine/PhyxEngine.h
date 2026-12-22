#ifndef PHYX_NATIVE_ENGINE_H
#define PHYX_NATIVE_ENGINE_H

#ifdef __cplusplus
extern "C" {
#endif

/* Each handle owns one calculation document. Calls are serialized internally
 * and may run on a worker thread. Input/output are UTF-8 JSON. Numeric values cross the boundary
 * as strings, never as IEEE Double. Returned strings belong to the caller. */
void *phyx_engine_create(void);
void phyx_engine_destroy(void *engine);
char *phyx_engine_request(void *engine, const char *json);
void phyx_engine_free(char *json);

#ifdef __cplusplus
}
#endif
#endif
