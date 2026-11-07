// N-API binding of repair.c: the kernel reads and writes one ArrayBuffer given to init().
#include <node_api.h>
#include <stdint.h>

extern char *BASE;
double sr_evaluate(uint32_t at, int gradient);
double sr_piece_loss(uint32_t at, int i, double x, double y, double theta, uint32_t axesAt, double cutoff);
double sr_piece_gradient(uint32_t at, int i, double x, double y, double theta, uint32_t axesAt);

static napi_ref keep = NULL;

static napi_value ret(napi_env env, double v) {
  napi_value out;
  napi_create_double(env, v, &out);
  return out;
}

static napi_value init(napi_env env, napi_callback_info info) {
  size_t argc = 1;
  napi_value argv[1];
  napi_get_cb_info(env, info, &argc, argv, NULL, NULL);
  void *data;
  size_t length;
  napi_get_arraybuffer_info(env, argv[0], &data, &length);
  if (keep) napi_delete_reference(env, keep);
  napi_create_reference(env, argv[0], 1, &keep);
  BASE = (char *)data;
  return NULL;
}

static napi_value evaluate(napi_env env, napi_callback_info info) {
  size_t argc = 2;
  napi_value argv[2];
  napi_get_cb_info(env, info, &argc, argv, NULL, NULL);
  uint32_t at;
  int32_t gradient;
  napi_get_value_uint32(env, argv[0], &at);
  napi_get_value_int32(env, argv[1], &gradient);
  return ret(env, sr_evaluate(at, gradient));
}

static napi_value piece(napi_env env, napi_callback_info info, int withGradient) {
  size_t argc = 7;
  napi_value argv[7];
  napi_get_cb_info(env, info, &argc, argv, NULL, NULL);
  uint32_t at, axesAt;
  int32_t i;
  double x, y, t, cutoff = 0;
  napi_get_value_uint32(env, argv[0], &at);
  napi_get_value_int32(env, argv[1], &i);
  napi_get_value_double(env, argv[2], &x);
  napi_get_value_double(env, argv[3], &y);
  napi_get_value_double(env, argv[4], &t);
  napi_get_value_uint32(env, argv[5], &axesAt);
  if (!withGradient) napi_get_value_double(env, argv[6], &cutoff);
  return ret(env, withGradient ? sr_piece_gradient(at, i, x, y, t, axesAt) : sr_piece_loss(at, i, x, y, t, axesAt, cutoff));
}
static napi_value pieceLoss(napi_env env, napi_callback_info info) { return piece(env, info, 0); }
static napi_value pieceGradient(napi_env env, napi_callback_info info) { return piece(env, info, 1); }

NAPI_MODULE_INIT() {
  napi_property_descriptor props[] = {
      {"init", NULL, init, NULL, NULL, NULL, napi_default, NULL},
      {"sr_evaluate", NULL, evaluate, NULL, NULL, NULL, napi_default, NULL},
      {"sr_piece_loss", NULL, pieceLoss, NULL, NULL, NULL, napi_default, NULL},
      {"sr_piece_gradient", NULL, pieceGradient, NULL, NULL, NULL, napi_default, NULL},
  };
  napi_define_properties(env, exports, 4, props);
  return exports;
}
