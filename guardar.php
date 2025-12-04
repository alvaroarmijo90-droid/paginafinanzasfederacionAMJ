<?php
require_once 'conexion.php';

// Obtener datos enviados por JavaScript
$data = json_decode(file_get_contents('php://input'), true);

if ($data) {
    // Aquí pones el código para guardar en cada tabla
    // Ejemplo para guardar estudiantes:
    foreach ($data['estudiantes'] as $estudiante) {
        $sql = "UPDATE estudiantes SET 
                monto_2026 = '{$estudiante['monto_2026']}',
                pagado_2026 = '{$estudiante['pagado_2026']}'
                WHERE id = {$estudiante['id']}";
        $conn->query($sql);
    }
    
    echo json_encode(['success' => true]);
} else {
    echo json_encode(['success' => false, 'error' => 'No data']);
}

$conn->close();
?>