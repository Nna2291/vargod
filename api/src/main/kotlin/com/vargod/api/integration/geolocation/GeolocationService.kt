package com.vargod.api.integration.geolocation

import com.fasterxml.jackson.annotation.JsonIgnoreProperties
import com.fasterxml.jackson.annotation.JsonProperty
import org.springframework.stereotype.Service
import org.springframework.web.client.RestClient
import org.springframework.web.client.RestClientException

data class GeolocationView(
    val ip: String,
    val city: String?,
    val region: String?,
    val country: String,
    val countryName: String?,
    val latitude: Double?,
    val longitude: Double?,
    val timezone: String?,
)

@JsonIgnoreProperties(ignoreUnknown = true)
data class IpWhoIsResponse(
    val ip: String? = null,
    val city: String? = null,
    val region: String? = null,
    @JsonProperty("country") val country: String? = null,
    @JsonProperty("country_code") val countryCode: String? = null,
    val latitude: Double? = null,
    val longitude: Double? = null,
    val timezone: IpWhoIsTimezone? = null,
)

@JsonIgnoreProperties(ignoreUnknown = true)
data class IpWhoIsTimezone(
    val id: String? = null,
)

class GeolocationProviderException(
    message: String,
    cause: Throwable? = null,
) : RuntimeException(message, cause)

@Service
class GeolocationService(
    private val client: RestClient,
) {
    fun lookup(rawIp: String): GeolocationView {
        val ip = rawIp.trim()
        require(isIpAddress(ip)) { "A valid IPv4 or IPv6 address is required" }

        val result =
            try {
                client
                    .get()
                    .uri("/{ip}", ip)
                    .retrieve()
                    .body(IpWhoIsResponse::class.java)
            } catch (exception: RestClientException) {
                throw GeolocationProviderException("Geolocation provider request failed", exception)
            } ?: throw GeolocationProviderException("Geolocation provider returned an empty response")

        val country = result.countryCode ?: result.country
        if (result.ip.isNullOrBlank() || country.isNullOrBlank()) {
            throw GeolocationProviderException("Geolocation provider response is missing required fields")
        }
        return GeolocationView(
            ip = result.ip,
            city = result.city,
            region = result.region,
            country = country,
            countryName = result.country,
            latitude = result.latitude,
            longitude = result.longitude,
            timezone = result.timezone?.id,
        )
    }

    private fun isIpAddress(value: String): Boolean {
        if (value.contains(':')) {
            return try {
                java.net.InetAddress.getByName(value) is java.net.Inet6Address
            } catch (_: java.net.UnknownHostException) {
                false
            }
        }
        val octets = value.split('.')
        return octets.size == 4 &&
            octets.all { octet ->
                octet.isNotEmpty() && octet.length <= 3 && octet.all(Char::isDigit) && octet.toIntOrNull() in 0..255
            }
    }
}
