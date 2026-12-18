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

class AuthenticationSteps {
    private val client = HttpClient.newHttpClient()
    private val baseUrl = System.getenv("VARGOD_BASE_URL") ?: "http://localhost:8080"
    private val appDbUrl = System.getenv("APP_DB_URL")
    private val password = System.getenv("E2E_PASSWORD") ?: "bdd-${UUID.randomUUID()}-A9!"
    private lateinit var email: String
    private var token: String? = null
    private var status: Int = 0
    private var body: String = ""

    @After
    fun cleanupTestUser() {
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

    @Given("a unique researcher identity")
    fun uniqueIdentity() {
        email = "bdd-${UUID.randomUUID()}@example.test"
    }

    @Given("a registered researcher")
    fun registeredResearcher() {
        email = "bdd-${UUID.randomUUID()}@example.test"
        val response = post("/api/auth/register", """{"email":"$email","password":"$password"}""")
        assertThat(response.statusCode()).isEqualTo(201)
    }

    @When("the researcher registers and logs in with the same password")
    fun registerAndLogin() {
        val registered = post("/api/auth/register", """{"email":"$email","password":"$password"}""")
        assertThat(registered.statusCode()).isEqualTo(201)
        val loggedIn = post("/api/auth/login", """{"email":"$email","password":"$password"}""")
        status = loggedIn.statusCode()
        body = loggedIn.body()
        token = Regex(""""token":"([^"]+)"""").find(body)?.groupValues?.get(1)
    }

    @When("the researcher submits an incorrect password")
    fun wrongPassword() {
        val response = post("/api/auth/login", """{"email":"$email","password":"wrong-password"}""")
        status = response.statusCode()
        body = response.body()
    }

    @Then("the API returns a bearer token")
    fun bearerTokenReturned() {
        assertThat(status).isEqualTo(200)
        assertThat(token).isNotBlank()
    }

    @And("the token identifies the researcher at the profile endpoint")
    fun tokenIdentifiesResearcher() {
        val request =
            HttpRequest
                .newBuilder(URI.create("$baseUrl/api/auth/me"))
                .header("Authorization", "Bearer ${checkNotNull(token)}")
                .GET()
                .build()
        val response = client.send(request, HttpResponse.BodyHandlers.ofString())
        assertThat(response.statusCode()).isEqualTo(200)
        assertThat(response.body()).contains(email)
    }

    @Then("the API returns HTTP {int}")
    fun responseStatus(expected: Int) {
        assertThat(status).isEqualTo(expected)
    }

    @And("the response does not contain an access token")
    fun responseDoesNotLeakToken() {
        assertThat(body).doesNotContain("token")
    }

    private fun post(
        path: String,
        json: String,
    ): HttpResponse<String> {
        val request =
            HttpRequest
                .newBuilder(URI.create("$baseUrl$path"))
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(json))
                .build()
        return client.send(request, HttpResponse.BodyHandlers.ofString())
    }
}
