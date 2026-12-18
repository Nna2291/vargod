package com.vargod.ui.cli

import com.vargod.domain.DomainException
import com.vargod.domain.ValidationException
import com.vargod.domain.ValidationStatus
import com.vargod.ui.cli.command.CommandContext
import com.vargod.ui.cli.command.QuitSignal
import com.vargod.ui.cli.router.CommandRouter
import com.vargod.ui.cli.session.Mode
import org.slf4j.LoggerFactory

class MainLoop(
    private val router: CommandRouter,
    private val ctx: CommandContext,
) {
    private val log = LoggerFactory.getLogger(MainLoop::class.java)

    fun run() {
        ctx.console.write("Vargod CLI — type 'help' to list commands, 'quit' to exit.")
        log.info("Главный цикл CLI запущен")
        while (true) {
            val line = ctx.console.readLine("vargod${tag()}> ") ?: break
            if (line.isNotBlank() && !dispatch(line)) return
        }
        log.info("Главный цикл CLI завершён")
    }

    private fun dispatch(line: String): Boolean {
        // Каждое действие пользователя фиксируется в лог-файле (уровень INFO).
        log.info("Действие пользователя [{}]: {}", ctx.session.mode, line)
        return try {
            router.dispatch(line, ctx)
            true
        } catch (_: QuitSignal) {
            handleQuit()
            false
        } catch (e: ValidationException) {
            handleValidation(line, e)
            true
        } catch (e: DomainException) {
            handleDomainError(line, e)
            true
        } catch (e: NumberFormatException) {
            handleNumberError(line, e)
            true
        } catch (e: IllegalArgumentException) {
            handleInputError(line, e)
            true
        } catch (e: IllegalStateException) {
            handleStateError(line, e)
            true
        } catch (e: Exception) {
            handleUnexpectedError(line, e)
            true
        }
    }

    private fun handleQuit() {
        log.info("Действие пользователя: выход из приложения")
        ctx.console.write("Bye.")
    }

    private fun handleValidation(
        line: String,
        error: ValidationException,
    ) {
        val failed = error.results.count { it.status == ValidationStatus.FAIL }
        log.warn("Валидация не пройдена для команды '{}': нарушений — {}", line, failed)
        ctx.console.writeError("validation failed:")
        error.results
            .filter { it.status == ValidationStatus.FAIL }
            .forEach { ctx.console.writeError("  - ${it.message ?: it.validatorId.toString()}") }
    }

    private fun handleDomainError(
        line: String,
        error: DomainException,
    ) {
        log.warn("Доменная ошибка при команде '{}': {}: {}", line, error.javaClass.simpleName, error.message)
        ctx.console.writeError("${error.javaClass.simpleName}: ${error.message}")
    }

    private fun handleNumberError(
        line: String,
        error: NumberFormatException,
    ) {
        log.warn("Ошибка разбора числа в команде '{}': {}", line, error.message)
        ctx.console.writeError("bad number: ${error.message}")
    }

    private fun handleInputError(
        line: String,
        error: IllegalArgumentException,
    ) {
        log.warn("Некорректный ввод в команде '{}': {}", line, error.message)
        ctx.console.writeError("bad input: ${error.message}")
    }

    private fun handleStateError(
        line: String,
        error: IllegalStateException,
    ) {
        log.warn("Некорректное состояние при команде '{}': {}", line, error.message)
        ctx.console.writeError("invalid state: ${error.message}")
    }

    private fun handleUnexpectedError(
        line: String,
        error: Exception,
    ) {
        // Любое необработанное исключение пишется в лог с полным стектрейсом.
        log.error("Необработанное исключение при команде '{}'", line, error)
        ctx.console.writeError("${error.javaClass.simpleName}: ${error.message}")
    }

    private fun tag(): String =
        when (ctx.session.mode) {
            Mode.GUEST -> " [guest]"
            Mode.RESEARCHER -> " [researcher]"
            Mode.ADMIN -> " [admin]"
        }
}
