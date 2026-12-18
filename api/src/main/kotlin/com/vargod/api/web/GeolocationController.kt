package com.vargod.api.web

import com.vargod.api.integration.geolocation.GeolocationService
import com.vargod.api.integration.geolocation.GeolocationView
import io.swagger.v3.oas.annotations.Operation
import io.swagger.v3.oas.annotations.tags.Tag
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.PathVariable
import org.springframework.web.bind.annotation.RequestMapping
import org.springframework.web.bind.annotation.RestController

@RestController
@RequestMapping("/api/integrations/geolocation")
@Tag(name = "External integrations", description = "Calls to configured external providers")
class GeolocationController(
    private val geolocationService: GeolocationService,
) {
    @GetMapping("/{ip}")
    @Operation(summary = "Look up the location of an IP address through the configured provider")
    fun lookup(
        @PathVariable ip: String,
    ): GeolocationView = geolocationService.lookup(ip)
}
