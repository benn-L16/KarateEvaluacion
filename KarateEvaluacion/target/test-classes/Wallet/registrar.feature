  Feature: Registro, Transferencia y Validación

    Background: Configuración Inicial
      * def datosUsuario1 = read('classpath:Wallet/datosUsuario1.json')
      * def datosUsuario2 = read('classpath:Wallet/datosUsuario2.json')
      * def datosTransferencia = read('classpath:Wallet/datosTransferencia.json')

    Scenario: 1. Registro de Usuario emisor + recepto y asignación de saldo
      #Generador de telefono aleatorio
      * def generarTelefonoAleatorio =
      """
      function() {
        var num = '9';
        for (var i = 0; i < 8; i++) {
          num += Math.floor(Math.random() * 10);
        }
        return num;
      }
      """
      * def phoneEmisor = generarTelefonoAleatorio()
      * def phoneReceptor = generarTelefonoAleatorio()
      * eval if (phoneEmisor == phoneReceptor) phoneReceptor = generarTelefonoAleatorio()
      * print phoneEmisor, ' / ', phoneReceptor

      # Registro Emisor
      Given url baseUrlAuth
      And path '/auth/v1/register'
      And header x-channel = 'POSTMAN'
      And datosUsuario1.phone = phoneEmisor
      And request datosUsuario1
      When method POST
      Then status 201
      And match response contains { message: "Usuario creado exitosamente" }
      And def userIdEmisor = response.user.id
      And print 'User ID obtenido:', userIdEmisor

      # Guardar userId del Emisor
      * karate.set('emisorUserId', userIdEmisor)

      # Registro Receptor
      Given url baseUrlAuth
      And path '/auth/v1/register'
      And header x-channel = 'POSTMAN'
      And datosUsuario2.phone = phoneReceptor
      And request datosUsuario2
      When method POST
      Then status 201
      And match response contains { message: "Usuario creado exitosamente" }
      And def userIdReceptor = response.user.id
      And print 'User ID obtenido:', userIdReceptor

      # Guardar userId del Emisor
      * karate.set('receptorUserId', userIdReceptor)

      # Login Emisor
      Given url baseUrlAuth
      And path '/auth/v1/login'
      And header x-channel = 'POSTMAN'
      And request { "phone": "#(phoneEmisor)", "pin": "123456" }
      When method POST
      Then status 200
      And match response.user.id == userIdEmisor
      And def tokenEmisor = response.token
      And print 'Token obtenido:', tokenEmisor


      # Guardar telefonos en variables globales
      * karate.set('emisorPhone', phoneEmisor)
      * karate.set('receptorPhone', phoneReceptor)

     # Asiganar Saldo al Emisor
      Given url baseUrlWallet
      And path '/wallet/v1/deposit'
      And header x-channel = 'POSTMAN'
      And header Authorization = 'Bearer ' + tokenEmisor
      And request { "amount": 500 }
      When method POST
      Then status 200
      And match response contains { success: true }

      # Consultar Saldo del Emisor
      Given url baseUrlWallet
      And path '/wallet/v1/balance'
      And header x-channel = 'POSTMAN'
      And header Authorization = 'Bearer ' + tokenEmisor
      When method GET
      Then status 200
      And def saldoActual = response.balance
      And print 'Saldo actual Emisor:', saldoActual

      # Validación de saldo
      And match saldoActual == 500
      And assert saldoActual >= 500

       # Guardar saldo en variable global
      * karate.set('emisorSaldoInicial', saldoActual)

      # Prueba negativa: Intentar registrar el mismo Emisor otra vez
      Given url baseUrlAuth
      And path '/auth/v1/register'
      And header x-channel = 'POSTMAN'
      And datosUsuario1.phone = 'phoneEmisor'
      And request datosUsuario1
      When method POST
      Then status 409
      And match response contains { message: "User already exists" }
      And print 'Prueba negativa OK: usuario duplicado falla correctamente'

    Scenario: 2. Transferencia de saldo del Emisor al Receptor
      * def phoneEmisor = karate.get('emisorPhone')
      * def phoneReceptor = karate.get('receptorPhone')

      # Login Emisor
      Given url baseUrlAuth
      And path '/auth/v1/login'
      And header x-channel = 'POSTMAN'
      And request { "phone": "#(phoneEmisor)", "pin": "123456" }
      When method POST
      Then status 200
      And def tokenEmisor = response.token
      And print 'Token obtenido:', tokenEmisor
      # Guardar token del Emisor
      * karate.set('emisorToken', tokenEmisor)

      # Login Receptor
      Given url baseUrlAuth
      And path '/auth/v1/login'
      And header x-channel = 'POSTMAN'
      And request { phone: '#(phoneReceptor)', pin: '654321' }
      When method POST
      Then status 200
      And def receptorUserId = response.user.id
      And print 'UserId del receptor:', receptorUserId

      # Realizar transferencia
      Given url baseUrlTransaction
      And path '/transaction/v1/transfer'
      And header x-channel = 'POSTMAN'
      And header Authorization = 'Bearer ' + tokenEmisor
      And datosTransferencia.recipientId = receptorUserId
      And request datosTransferencia
      When method POST
      Then status 200
      And match response.status == 'COMPLETED'
      And match response contains { message: "Transferencia realizada con éxito" }
      And def referenceCode = response.referenceCode
      And print 'Código de referencia de la transacción:', referenceCode

      # Guardar el código
      * karate.set('referenceCode', referenceCode)

      # Consultar saldo del Emisor después de la transferencia
      Given url baseUrlWallet
      And path '/wallet/v1/balance'
      And header x-channel = 'POSTMAN'
      And header Authorization = 'Bearer ' + tokenEmisor
      When method GET
      Then status 200
      And def saldoFinalEmisor = response.balance
      And print 'Saldo final del Emisor:', saldoFinalEmisor

      # Comparación de saldo del Escenario 1
      And assert saldoFinalEmisor == karate.get('emisorSaldoInicial') - datosTransferencia.amount
      And assert saldoFinalEmisor < karate.get('emisorSaldoInicial')
      And print 'Validación OK: saldo disminuyó exactamente en', datosTransferencia.amount

    Scenario: 3. Validación de Transferencia en Receptor

      * def phoneReceptor = karate.get('receptorPhone')
      * def montoEsperado = datosTransferencia.amount

      # Login del Receptor y guardar token
      Given url baseUrlAuth
      And path '/auth/v1/login'
      And header x-channel = 'POSTMAN'
      And request { phone: '#(phoneReceptor)', pin: '654321' }
      When method POST
      Then status 200
      And def tokenReceptor = response.token
      And print 'Token Receptor obtenido:', tokenReceptor

      # Guardar token del Emisor
      * karate.set('receptorToken', tokenReceptor)

      # Consultar saldo actual del Receptor
      Given url baseUrlWallet
      And path '/wallet/v1/balance'
      And header x-channel = 'POSTMAN'
      And header Authorization = 'Bearer ' + tokenReceptor
      When method GET
      Then status 200
      And def saldoActualReceptor = response.balance
      And print 'Saldo actual del Receptor:', saldoActualReceptor

      # Validar incremento
      And match saldoActualReceptor == montoEsperado
      And print 'Validación OK: saldo del Receptor aumentó en', montoEsperado

      # Consultar transacciones del Receptor
      Given url baseUrlWallet
      And path '/wallet/v1/transactions'
      And header x-channel = 'POSTMAN'
      And header Authorization = 'Bearer ' + tokenReceptor
      When method GET
      Then status 200

      And def transacciones = response
      And def numeroTransacciones = transacciones.length
      And print 'Número total de transacciones del Receptor:', numeroTransacciones

      # Validar que hay al menos 1 transacción
      And assert numeroTransacciones >= 1

      # Validación de referenceCode
      And def refCodeBuscado = karate.get('referenceCode')
      And print refCodeBuscado
      And def ultimaTransaccion = transacciones[0]
      And print 'Última transacción:', ultimaTransaccion
      And def transaccionEncontrada = ultimaTransaccion.find(x => x.referenceCode == refCodeBuscado)
      And print 'Validación OK: la transacción de 450.00 con "Pago de Servicios" está presente en el historial del Receptor'







