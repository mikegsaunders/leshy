package com.leshy.app

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import com.trilead.ssh2.auth.SignatureProxy
import com.trilead.ssh2.signature.ECDSASHA2Verify
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.PrivateKey
import java.security.PublicKey
import java.security.SecureRandom
import java.security.spec.ECGenParameterSpec

private const val STORE = "AndroidKeyStore"
private const val NAME = "phone"
private const val PHONE = "\$HOME/.local/bin/leshy phone"

class Key private constructor(private val public: PublicKey, private val private: PrivateKey) {
    private val kind = ECDSASHA2Verify.ECDSASHA2NISTP256Verify.get()

    val line: String
        get() {
            val blob = Base64.encodeToString(kind.encodePublicKey(public), Base64.NO_WRAP)
            return "restrict,command=\"$PHONE\" ${kind.keyFormat} $blob leshy-phone"
        }

    val signer = object : SignatureProxy(public) {
        override fun sign(message: ByteArray, hash: String): ByteArray =
            kind.generateSignature(message, private, SecureRandom())
    }

    companion object {
        val mine: Key by lazy {
            val store = KeyStore.getInstance(STORE).apply { load(null) }
            if (!store.containsAlias(NAME)) {
                val spec = KeyGenParameterSpec.Builder(NAME, KeyProperties.PURPOSE_SIGN)
                    .setAlgorithmParameterSpec(ECGenParameterSpec("secp256r1"))
                    .setDigests(KeyProperties.DIGEST_SHA256)
                    .build()
                KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC, STORE)
                    .apply { initialize(spec) }
                    .generateKeyPair()
            }
            Key(store.getCertificate(NAME).publicKey, store.getKey(NAME, null) as PrivateKey)
        }
    }
}
