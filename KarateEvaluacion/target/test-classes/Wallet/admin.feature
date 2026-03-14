Feature: Flujo Administrador

  Background: Configuración Inicial
    * header Content-Type = 'application/json'
    * def adminCredentials = read('classpath:Wallet/adminCredentials.json')

  Scenario: Validar transacción de la operación
    # Login como administrador
    Given url baseUrlAdmin
    And path '/admin/v1/login'
    And header x-channel = 'POSTMAN'
    And request adminCredentials
    When method POST
    Then status 200
    And def adminToken = response.token
    And print 'Token Administrador obtenido:', adminToken

    # Guardamos el token
    * karate.set('adminToken', adminToken)

    # Consultar todas las transacciones (vista admin)
    Given url baseUrlAdmin
    And path '/admin/v1/transactions'
    And header x-channel = 'POSTMAN'
    And header Authorization = 'Bearer ' + adminToken
    When method GET
    Then status 200
    And def transacciones = response
    And def numeroTotalTransacciones = transacciones.length
    And print 'Número total de transacciones encontradas:', numeroTotalTransacciones
    # Validamos el codigo de la transacción
    And def refCodeBuscado = karate.get('referenceCode')
    And print refCodeBuscado
    And def transaccionEncontrada = transacciones.find(x => x.referenceCode == refCodeBuscado)
    And assert transaccionEncontrada != null
    And print 'Transacción encontrada:', transaccionEncontrada

