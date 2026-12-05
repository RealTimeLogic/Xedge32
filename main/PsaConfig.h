/* Included only for ESP-IDF PSA builds, before BAS configuration headers.
 * Match SharkSSL's ML-KEM provider requirements. Native PQC is unchanged.
 */
#ifndef XEDGE_PSA_CONFIG_H
#define XEDGE_PSA_CONFIG_H

#include <psa/crypto.h>

#if !defined(PSA_ALG_ML_KEM) || !defined(PSA_KEY_TYPE_ML_KEM_KEY_PAIR) || \
    !defined(PSA_KEY_TYPE_ML_KEM_PUBLIC_KEY)
#undef SHARKSSL_ENABLE_PQC
#define SHARKSSL_ENABLE_PQC 0
#endif

#endif
