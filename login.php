<?php
require_once 'conexion.php';

$data = json_decode(file_get_contents('php://input'), true);

if ($data && isset($data['usuario']) && isset($data['password'])) {
    $usuario = $conn->real_escape_string($data['usuario']);
    $password = $conn->real_escape_string($data['password']);
    
    // Buscar usuario
    $sql = "SELECT * FROM usuarios WHERE username = '$usuario' AND activo = 1";
    $result = $conn->query($sql);
    
    if ($result->num_rows > 0) {
        $row = $result->fetch_assoc();
        
        // Verificar contraseña (SHA-256)
        if (hash('sha256', $password) === $row['password_hash']) {
            echo json_encode([
                'success' => true,
                'tipo' => $row['tipo'],
                'mensaje' => 'Login exitoso'
            ]);
        } else {
            echo json_encode([
                'success' => false,
                'mensaje' => 'Contraseña incorrecta'
            ]);
        }
    } else {
        echo json_encode([
            'success' => false,
            'mensaje' => 'Usuario no encontrado'
        ]);
    }
} else {
    echo json_encode([
        'success' => false,
        'mensaje' => 'Datos incompletos'
    ]);
}

$conn->close();
?>