import XCTest

/// Los recorridos de la app en el simulador, con una captura de cada uno.
///
/// Los lanza .github/workflows/iphone.yml. Del lado del Mac corre herramientas/ci/control.py, que
/// corta y devuelve la red del simulador y le pasa a la prueba el código de entrada. La prueba le
/// habla por http://127.0.0.1 (BT_CONTROL). El correo con el que entra va en BT_CORREO.
final class RecorridosUITests: XCTestCase {
    private let app = XCUIApplication()
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    private var entorno: [String: String] { ProcessInfo.processInfo.environment }
    private var control: String { entorno["BT_CONTROL"] ?? "http://127.0.0.1:8765" }

    override func setUp() {
        super.setUp()
        continueAfterFailure = true
    }

    /// El idioma del teléfono, para el siguiente arranque de la app.
    private func idioma(_ lengua: String, _ region: String) {
        app.launchArguments = ["-AppleLanguages", "(\(lengua))", "-AppleLocale", region]
    }

    func testRecorridos() throws {
        let correo = entorno["BT_CORREO"] ?? ""
        // Con BT_CLAVE (una cuenta de revisión con contraseña) la prueba entra sola, sin esperar ningún código.
        let contrasena = entorno["BT_CLAVE"] ?? ""

        // 0. La primera vez, sin red: la página propia de la app. En español con el teléfono en español y en inglés con
        //    cualquier otro (inglés primero, 22/12/2026).
        XCTContext.runActivity(named: "Primera vez sin red") { _ in
            pedir("cortar")
            idioma("fr", "fr_FR")
            app.launch()
            XCTAssertTrue(texto("No connection").waitForExistence(timeout: 40), "No salió en inglés la página de sin red")
            sleep(2)   // que llegue a pintarse
            captura("00-primera-vez-sin-red-ingles")
            app.terminate()
            idioma("es", "es_ES")
            app.launch()
            XCTAssertTrue(texto("No hay conexión").waitForExistence(timeout: 40), "No salió la página de sin red")
            captura("00-primera-vez-sin-red")
            pedir("volver")
            boton(contiene: "Probar otra vez")?.tap()
        }

        // 1. Arranque. La web está abierta desde el 9/12/2026 y la app abre el mapa sin pedir cuenta. Si vuelve a estar
        //    cerrada, sale la puerta y se entra por ella, como antes.
        var conPuerta = false
        XCTContext.runActivity(named: "Arranque") { _ in
            if app.state != .runningForeground { app.launch() }
            let fin = Date().addingTimeInterval(90)
            while Date() < fin && !conPuerta && !mapaALaVista() {
                conPuerta = campoTexto(placeholder: "tu@correo.com").exists
                usleep(500_000)
            }
            XCTAssertTrue(conPuerta || mapaALaVista(), "No salió ni el mapa ni la puerta")
            sleep(2)
            if conPuerta { cerrarTeclado() }
            captura(conPuerta ? "01-arranque-puerta" : "01-arranque")
        }

        // Sin cuenta (la vuelta lanzada con «entrar» apagado) no se puede pasar de la puerta cerrada: lo de arriba vale
        // para ver que la app compila y arranca, y la vuelta acaba aquí en verde.
        if conPuerta && correo.isEmpty {
            throw XCTSkip("Sin BT_CORREO: la vuelta llega hasta la puerta")
        }

        // 2. Entrar con correo y código, o con contraseña si la hay.
        XCTContext.runActivity(named: "Entrar con correo y código") { _ in
            guard conPuerta else { return }
            let campo = campoTexto(placeholder: "tu@correo.com")
            campo.tap()
            campo.typeText(correo)
            cerrarTeclado()
            boton(contiene: "Continuar")?.tap()

            // Con contraseña puesta, la puerta pide antes la contraseña: se pide el código. El botón queda
            // debajo de la barra del teclado, así que primero se cierra el teclado.
            let clave = app.webViews.secureTextFields.firstMatch
            let codigo = campoTexto(placeholder: "000000")
            let hasta = Date().addingTimeInterval(40)
            while Date() < hasta && !clave.exists && !codigo.exists { usleep(500_000) }
            if clave.exists && !codigo.exists && !contrasena.isEmpty {
                clave.tap()
                clave.typeText(contrasena)
                cerrarTeclado()
                let entrar = app.webViews.buttons.matching(NSPredicate(format: "label ==[c] 'Entrar'")).firstMatch
                if entrar.waitForExistence(timeout: 5) { entrar.tap() }
                return   // con contraseña no hay código que esperar
            }
            if clave.exists && !codigo.exists {
                cerrarTeclado()
                if let otra = boton(contiene: "Mándame un código", espera: 5) { otra.tap() }
            }
            guard codigo.waitForExistence(timeout: 40) else {
                captura("02-sin-pantalla-de-codigo")
                XCTFail("No salió la pantalla del código")
                return
            }
            sleep(1)
            cerrarTeclado()
            captura("02-codigo-pedido")
            nota("esperando-codigo")
            guard let numero = esperarCodigo(minutos: 12) else { XCTFail("No llegó el código"); return }
            codigo.tap()
            codigo.typeText(numero)
            cerrarTeclado()
            boton(contiene: "Entrar")?.tap()
            // Una cuenta sin contraseña: la puerta propone ponerla. Se entra sin ella (no se toca la cuenta).
            sleep(4)
            let sinClave = app.webViews.descendants(matching: .any)
                .matching(NSPredicate(format: "label CONTAINS[c] 'entrar sin contraseña'")).firstMatch
            if sinClave.waitForExistence(timeout: 6) {
                cerrarTeclado()
                sinClave.tap()
            }
        }

        // 3. El mapa. Al entrar, la web pide la posición (el aviso de iOS, con el texto de la app) y la
        //    primera vez pregunta qué años se quieren ver; luego, el recorrido de bienvenida y las cookies.
        XCTContext.runActivity(named: "Mapa") { _ in
            XCTAssertTrue(esperarMapa(segundos: 90), "No salió el mapa")
            despejar()
            sleep(10)   // que pinte el fondo y los puntos, y que el service worker guarde la web
            despejar()
            XCTAssertTrue(permisoCapturado, "No salió el permiso de la posición")
            captura("03-mapa")
        }

        // 4. Cerca de mí: el punto azul donde está el simulador (el Paseo del Prado).
        XCTContext.runActivity(named: "Cerca de mí") { _ in
            guard let ubicacion = visible("Ir a mi ubicación", segundos: 10) else { XCTFail("No está el botón de mi ubicación"); return }
            ubicacion.tap()
            despejar()
            sleep(6)
            captura("05-cerca-de-mi")
        }

        // 5. Una ficha, buscando (y si no, por su enlace).
        XCTContext.runActivity(named: "Ficha") { _ in
            let largo = campoTexto(placeholder: "Obra, arquitecto o lugar")
            let buscador = largo.waitForExistence(timeout: 5) ? largo : campoTexto(placeholder: "Buscar")
            if buscador.waitForExistence(timeout: 10) {
                buscador.tap()
                // Al tocarlo se abre a todo lo ancho y cambia de rótulo: el que se ha tocado ya no está.
                let corto = campoTexto(placeholder: "Buscar")
                let abierto = largo.waitForExistence(timeout: 6) ? largo : corto
                if abierto.waitForExistence(timeout: 4) {
                    abierto.typeText("Museo del Prado")
                    sleep(3)
                } else {
                    captura("06-buscador-sin-campo")
                }
                let resultado = app.webViews.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Villanueva'")).firstMatch
                if resultado.waitForExistence(timeout: 10) { resultado.tap() } else { abrirEnlace("builtalist://?obra=bt-swejigh") }
            } else {
                abrirEnlace("builtalist://?obra=bt-swejigh")
            }
            cerrarTeclado()
            sleep(6)
            despejar()
            captura("06-ficha")
            // Compartir: la hoja del sistema. En un simulador recién arrancado puede tardar más de medio minuto, y si no se la
            // espera sale después, encima de la guía, y no deja darle a «Empezar».
            if let compartir = visible("Compartir", segundos: 5) {
                compartir.tap()
                let hoja = app.descendants(matching: .any)
                    .matching(NSPredicate(format: "label == 'Copiar' OR label == 'Copy'")).firstMatch
                if !hoja.waitForExistence(timeout: 60) { sleep(5) }
                sleep(1)
                captura("07-compartir")
                // Se cierra sin compartir: con su botón, tocando fuera o bajándola.
                let cerrar = app.buttons.matching(NSPredicate(format: "label == 'Cerrar' OR label == 'Close'")).firstMatch
                if cerrar.exists { cerrar.tap() } else { app.swipeDown() }
                sleep(2)
                for _ in 0..<4 where hoja.exists {
                    app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.25)).tap()
                    sleep(2)
                    if hoja.exists { app.swipeDown(); sleep(2) }
                }
            }
        }

        // 6. Una guía sonando, también con la app detrás y en la pantalla de bloqueo.
        XCTContext.runActivity(named: "Guía sonando") { _ in
            abrirEnlace("builtalist://?guia=alhambra")
            sleep(4)
            despejar()
            // La guía abre por su portada, con «Empezar» («Seguir», si ya se oyó algo). Si no se ve, se sube la hoja poco a poco.
            let arranques = ["Empezar", "Seguir", "Escuchar"]
            _ = app.webViews.buttons["Empezar"].waitForExistence(timeout: 40)
            for _ in 0..<4 where visible(arranques, segundos: 1) == nil {
                app.webViews.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
                    .press(forDuration: 0.05, thenDragTo: app.webViews.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)))
                sleep(1)
            }
            guard let escuchar = visible(arranques, segundos: 5) else {
                captura("08-sin-guia")
                XCTFail("No salió la guía")
                return
            }
            sleep(2)
            escuchar.tap()
            sleep(3)
            // El primer trozo ("Antes de empezar") dura 25 s: se pasa al capítulo siguiente, que es largo, para
            // que siga sonando todo lo que dura la prueba.
            visible("Capítulo siguiente", segundos: 3)?.tap()
            sleep(5)
            captura("08-guia-sonando")
            // Con la guía sonando, cada pregunta sobre la página le cuesta al Mac de GitHub entre 6 y 15 segundos: aquí
            // se hace una sola cada vez, y no las cuatro o cinco de visible().
            let pausa = app.webViews.buttons["Pausa"].firstMatch
            XCTAssertTrue(pausa.waitForExistence(timeout: 20), "La guía no está sonando")

            // Con la app detrás: los mandos en el centro de notificaciones (la pantalla de bloqueo).
            XCUIDevice.shared.press(.home)
            sleep(4)
            springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.005))
                .press(forDuration: 0.1, thenDragTo: springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.7)))
            sleep(3)
            captura("09-pantalla-de-bloqueo")
            // Y con la pantalla de bloqueo de verdad, si este simulador deja.
            let bloquear = NSSelectorFromString("pressLockButton")
            if XCUIDevice.shared.responds(to: bloquear) {
                XCUIDevice.shared.perform(bloquear)
                sleep(4)
                captura("10-bloqueado")
                XCUIDevice.shared.press(.home)
                sleep(2)
            }
            springboard.swipeUp()
            app.activate()
            sleep(2)
            captura("11-guia-al-volver")
            // Sigue sonando si está «Pausa». Y si el capítulo (73 s) ha llegado a su final mientras tanto, la guía ha
            // pasado sola al paseo hasta el siguiente, que solo ocurre si ha sonado entero con la app detrás.
            let deCamino = app.webViews.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Andando al capítulo'")).firstMatch
            XCTAssertTrue(pausa.exists || deCamino.waitForExistence(timeout: 20), "La guía dejó de sonar con la app detrás")
        }

        // 7. Sin cobertura, con lo ya visto.
        XCTContext.runActivity(named: "Sin cobertura") { _ in
            pedir("cortar")
            app.terminate()
            app.launch()
            XCTAssertTrue(esperarMapa(segundos: 60), "Sin red no abrió el mapa guardado")
            sleep(10)
            despejar()
            captura("12-sin-cobertura")
            pedir("volver")
        }

        // 8. Un enlace que abre la app en su ficha.
        XCTContext.runActivity(named: "Enlace") { _ in
            XCUIDevice.shared.press(.home)
            sleep(2)
            abrirEnlace(entorno["BT_ENLACE"] ?? "builtalist://?obra=bt-2va5mpk")
            XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20), "El enlace no abrió la app")
            sleep(8)
            captura("13-enlace")
        }

        // 9. Lo que no va dentro de la app (norma 3.1.1 de Apple): ni la propina de Ko-fi ni nada que lleve a ella.
        XCTContext.runActivity(named: "Sin Ko-fi") { _ in
            abrirEnlace("builtalist://landing.html")
            sleep(6)
            let kofi = app.webViews.descendants(matching: .any)
                .matching(NSPredicate(format: "label CONTAINS[c] 'ko-fi' OR label CONTAINS[c] 'Invítame a un café'"))
            XCTAssertEqual(kofi.count, 0, "Dentro de la app sigue saliendo Ko-fi")
            captura("14-sin-kofi")
        }

        // 10. Con el teléfono en otro idioma, la app entera en inglés.
        XCTContext.runActivity(named: "En inglés") { _ in
            app.terminate()
            idioma("fr", "fr_FR")
            app.launch()
            XCTAssertTrue(campoTexto(placeholder: "Work, architect or place").waitForExistence(timeout: 60)
                || app.webViews.buttons["Go to my location"].waitForExistence(timeout: 30), "Con el teléfono en francés no sale en inglés")
            sleep(6)
            captura("15-en-ingles")
        }
    }

    // MARK: - Ayudas

    private func captura(_ nombre: String) {
        let adjunto = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        adjunto.name = nombre
        adjunto.lifetime = .keepAlways
        add(adjunto)
    }

    /// Un texto de la página, sea párrafo, título o lo que WebKit diga que es.
    private func texto(_ cadena: String) -> XCUIElement {
        app.webViews.descendants(matching: .any).matching(NSPredicate(format: "label == %@ OR value == %@", cadena, cadena)).firstMatch
    }

    private func campoTexto(placeholder: String) -> XCUIElement {
        let web = app.webViews
        let porValor = NSPredicate(format: "placeholderValue == %@ OR label == %@ OR value == %@", placeholder, placeholder, placeholder)
        let texto = web.textFields.matching(porValor).firstMatch
        if texto.exists { return texto }
        let busqueda = web.searchFields.matching(porValor).firstMatch
        if busqueda.exists { return busqueda }
        return texto
    }

    private func boton(contiene texto: String, espera: TimeInterval = 15) -> XCUIElement? {
        let b = app.webViews.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", texto)).firstMatch
        return b.waitForExistence(timeout: espera) ? b : nil
    }

    private var permisoCapturado = false
    /// La hoja de la primera vez, que tapa el mapa.
    private let pregunta = "¿Cuántas obras quieres ver?"

    /// Lo que puede tapar el mapa la primera vez, fuera: el aviso de iOS de la posición (se captura una vez
    /// y se permite "al usar la app"), "¿Cuántas obras quieres ver?" (se guarda tal cual), el recorrido de
    /// bienvenida ("Saltar"; al final, las cookies, que se rechazan) y el de instalar ("Ahora no").
    private func despejar() {
        for _ in 0..<4 {
            var algo = false
            let aviso = springboard.alerts.firstMatch
            if aviso.waitForExistence(timeout: 2) {
                if !permisoCapturado { captura("04-permiso-posicion"); permisoCapturado = true }
                let permitir = aviso.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'usar' OR label CONTAINS[c] 'While Using'")).firstMatch
                if permitir.exists { permitir.tap() } else if aviso.buttons.count > 1 { aviso.buttons.element(boundBy: 1).tap() }
                algo = true
                sleep(1)
            }
            if texto(pregunta).exists {
                let guardar = app.webViews.buttons["Guardar"]
                if tocable(guardar) { guardar.tap(); algo = true; sleep(1) }
            }
            for etiqueta in ["Saltar", "Rechazar", "Listo", "Ahora no", "Entendido"] {
                let b = app.webViews.buttons[etiqueta]
                if tocable(b) { b.tap(); algo = true; sleep(1) }
            }
            if !algo { break }
        }
    }

    private func cerrarAvisos() { despejar() }

    /// El mapa está cuando sale su botón de "Ir a mi ubicación" o el buscador; mientras tanto puede
    /// tapar algo de la primera vez (el aviso de la posición, la hoja de los años), que no cuenta como fallo.
    private func esperarMapa(segundos: Double) -> Bool {
        let fin = Date().addingTimeInterval(segundos)
        while Date() < fin {
            if mapaALaVista() { return true }
            usleep(500_000)
        }
        return false
    }

    private func mapaALaVista() -> Bool {
        app.webViews.buttons["Ir a mi ubicación"].exists || campoTexto(placeholder: "Obra, arquitecto o lugar").exists
            || campoTexto(placeholder: "Buscar").exists || springboard.alerts.firstMatch.exists || texto(pregunta).exists
    }

    /// Si se puede tocar. Desde iOS 27 (Xcode 27), isHittable en un elemento sin marco válido (el OK de la barra del
    /// teclado, por ejemplo) hace fallar la prueba en vez de dar false: antes se mira que tenga marco en pantalla.
    private func tocable(_ e: XCUIElement) -> Bool {
        guard e.exists else { return false }
        let marco = e.frame
        guard !marco.isEmpty, marco.width >= 1, marco.height >= 1, app.frame.intersects(marco) else { return false }
        return e.isHittable
    }

    /// El primer botón con esa etiqueta que se puede tocar (puede haber otro igual escondido).
    private func visible(_ etiqueta: String, segundos: Double) -> XCUIElement? { visible([etiqueta], segundos: segundos) }

    private func visible(_ etiquetas: [String], segundos: Double) -> XCUIElement? {
        let fin = Date().addingTimeInterval(segundos)
        let botones = app.webViews.buttons.matching(NSPredicate(format: "label IN %@", etiquetas))
        repeat {
            // Primero, el primero que salga. Mirarlos todos es recorrer la página entera, y con la guía sonando el Mac de
            // GitHub ha llegado a no contestar a tiempo.
            let primero = botones.firstMatch
            if tocable(primero) { return primero }
            for b in botones.allElementsBoundByIndex where tocable(b) {
                return b
            }
            usleep(500_000)
        } while Date() < fin
        return nil
    }

    /// Cierra el teclado con el OK de su barra (o tocando arriba, en el texto de la página).
    private func cerrarTeclado() {
        let ok = app.toolbars.buttons.matching(NSPredicate(format: "label == 'OK' OR label == 'Done' OR label == 'Aceptar'")).firstMatch
        if tocable(ok) { ok.tap(); usleep(600_000); return }
        if app.keyboards.count > 0 {
            app.webViews.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
            usleep(600_000)
        }
    }

    private func abrirEnlace(_ direccion: String) {
        guard let url = URL(string: direccion) else { return }
        XCUIDevice.shared.system.open(url)
        // iOS puede preguntar si abrir la app.
        let abrir = springboard.buttons.matching(NSPredicate(format: "label == 'Abrir' OR label == 'Open'")).firstMatch
        if abrir.waitForExistence(timeout: 4) { abrir.tap() }
    }

    /// Una orden al mando del Mac (herramientas/ci/control.py): por http y, si el simulador no deja,
    /// por un fichero en /tmp/bt-control (el simulador comparte el disco del Mac).
    @discardableResult
    private func pedir(_ orden: String) -> String? {
        var respuesta: String?
        var contesto = false
        if let url = URL(string: control + "/" + orden) {
            let hecho = expectation(description: orden)
            URLSession.shared.dataTask(with: url) { datos, r, _ in
                if let codigo = (r as? HTTPURLResponse)?.statusCode {
                    contesto = true
                    if codigo == 200, let d = datos { respuesta = String(data: d, encoding: .utf8) }
                }
                hecho.fulfill()
            }.resume()
            wait(for: [hecho], timeout: 90)
        }
        if contesto { return respuesta }
        return pedirPorFichero(orden)
    }

    private func pedirPorFichero(_ orden: String) -> String? {
        let base = URL(fileURLWithPath: "/tmp/bt-control")
        let nombre = "\(Int(Date().timeIntervalSince1970 * 1000))-" + orden.replacingOccurrences(of: "/", with: "_")
        let pedido = base.appendingPathComponent("ordenes").appendingPathComponent(nombre)
        let vuelta = base.appendingPathComponent("respuestas").appendingPathComponent(nombre)
        try? FileManager.default.createDirectory(at: pedido.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard (try? orden.write(to: pedido, atomically: true, encoding: .utf8)) != nil else { return nil }
        let fin = Date().addingTimeInterval(30)
        while Date() < fin {
            if let r = try? String(contentsOf: vuelta, encoding: .utf8) { return r.isEmpty ? nil : r }
            usleep(300_000)
        }
        return nil
    }

    private func nota(_ texto: String) { pedir("nota?t=" + texto) }

    private func esperarCodigo(minutos: Double) -> String? {
        let fin = Date().addingTimeInterval(minutos * 60)
        while Date() < fin {
            if let c = pedir("codigo")?.trimmingCharacters(in: .whitespacesAndNewlines), !c.isEmpty { return c }
            sleep(5)
        }
        return nil
    }
}
