package com.vargod.api.behavior

import io.cucumber.java.After
import io.cucumber.java.en.And
import io.cucumber.java.en.Given
import io.cucumber.java.en.Then
import io.cucumber.java.en.When
import org.assertj.core.api.Assertions.assertThat
import java.net.URI
import java.net.http.HttpClient
import java.net.http.HttpRequest
import java.net.http.HttpResponse
import java.sql.DriverManager
import java.util.UUID

class GeolocationSteps {
    private val client = HttpClient.newHttpClient()
    private val baseUrl = System.getenv("VARGOD_BASE_URL") ?: "http://localhost:8080"
    private val appDbUrl = System.getenv("APP_DB_URL")
    private val password = System.getenv("E2E_PASSWORD") ?: "bdd-${UUID.randomUUID()}-A9!"
    private lateinit var email: String
    private lateinit var token: String
    private var status: Int = 0
    private var body: String = ""

    @Given("an authenticated researcher for geolocation lookup")
    fun authenticatedResearcher() {
        email = "geo-bdd-${UUID.randomUUID()}@example.test"
        val response =
            send(
                "POST",
                "/api/auth/register",
                """{"email":"$email","password":"$password"}""",
            )
        assertThat(response.statusCode()).isEqualTo(201)
        token = Regex(""""token":"([^"]+)"""").find(response.body())?.groupValues?.get(1)
            ?: error("Registration response did not include a JWT")
    }

    @When("the researcher looks up the location of IP {string}")
    fun lookup(ip: String) {
        val response = send("GET", "/api/integrations/geolocation/$ip", bearer = true)
        status = response.statusCode()
        body = response.body()
    }

    @Then("the geolocation API returns HTTP {int}")
    fun statusIs(expected: Int) {
        assertThat(status).isEqualTo(expected)
    }

    @And("the geolocation response identifies IP {string} and country {string}")
    fun exactGeolocation(
        ip: String,
        country: String,
    ) {
        assertThat(body).contains("\"ip\":\"$ip\"")
        assertThat(body).contains("\"country\":\"$country\"")
    }

    @And("the geolocation response identifies IP {string} and a two-letter country code")
    fun realGeolocation(ip: String) {
        assertThat(body).contains("\"ip\":\"$ip\"")
        val country = Regex(""""country":"([A-Z]{2})"""").find(body)?.groupValues?.get(1)
        assertThat(country).isNotBlank()
    }

    @After
    fun cleanupResearcher() {
        if (!::email.isInitialized || appDbUrl.isNullOrBlank()) return
        DriverManager
            .getConnection(
                appDbUrl,
                System.getenv("APP_DB_USER") ?: "vargod",
                System.getenv("APP_DB_PASSWORD") ?: "vargod",
            ).use { connection ->
                connection.prepareStatement("DELETE FROM users WHERE LOWER(email) = LOWER(?)").use { statement ->
                    statement.setString(1, email)
                    statement.executeUpdate()
                }
            }
    }

    private fun send(
        method: String,
        path: String,
        json: String? = null,
        bearer: Boolean = false,
    ): HttpResponse<String> {
        val builder = HttpRequest.newBuilder(URI.create("$baseUrl$path"))
        if (bearer) builder.header("Authorization", "Bearer $token")
        if (json != null) builder.header("Content-Type", "application/json")
        val request =
            when (method) {
                "POST" -> builder.POST(HttpRequest.BodyPublishers.ofString(json ?: "{}")).build()
                else -> builder.GET().build()
            }
        return client.send(request, HttpResponse.BodyHandlers.ofString())
    }
}
