package com.vargod.api.integration.geolocation

import org.springframework.beans.factory.annotation.Value
import org.springframework.context.annotation.Bean
import org.springframework.context.annotation.Configuration
import org.springframework.web.client.RestClient

@Configuration
class GeolocationClientConfig {
    @Bean
    fun geolocationRestClient(
        builder: RestClient.Builder,
        @Value("\${vargod.geolocation.base-url:http://geolocation-mock:8080}") baseUrl: String,
    ): RestClient = builder.baseUrl(baseUrl.trimEnd('/')).build()
}
