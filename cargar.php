<?php
require_once 'conexion.php';

// Función para cargar todos los datos
function cargarTodo() {
    global $conn;
    
    $data = [];
    
    // 1. Cargar configuración (dashboard)
    $sql = "SELECT * FROM configuracion";
    $result = $conn->query($sql);
    $data['configuracion'] = [];
    while($row = $result->fetch_assoc()) {
        $data['configuracion'][$row['clave']] = $row['valor'];
    }
    
    // 2. Cargar estudiantes con cursos
    $sql = "SELECT c.nombre_curso, e.* 
            FROM estudiantes e 
            JOIN cursos c ON e.curso_id = c.id 
            ORDER BY c.nombre_curso, e.numero_estudiante";
    $result = $conn->query($sql);
    $data['estudiantes'] = [];
    while($row = $result->fetch_assoc()) {
        $data['estudiantes'][] = $row;
    }
    
    // 3. Cargar gastos
    $sql = "SELECT * FROM gastos ORDER BY fecha DESC";
    $result = $conn->query($sql);
    $data['gastos'] = [];
    while($row = $result->fetch_assoc()) {
        $data['gastos'][] = $row;
    }
    
    // 4. Cargar movimientos de caja
    $sql = "SELECT * FROM movimientos_caja ORDER BY fecha DESC";
    $result = $conn->query($sql);
    $data['movimientos'] = [];
    while($row = $result->fetch_assoc()) {
        $data['movimientos'][] = $row;
    }
    
    // 5. Cargar casilleros
    $sql = "SELECT * FROM casilleros ORDER BY numero";
    $result = $conn->query($sql);
    $data['casilleros'] = [];
    while($row = $result->fetch_assoc()) {
        $data['casilleros'][] = $row;
    }
    
    // 6. Cargar eventos
    $sql = "SELECT * FROM eventos WHERE activo = 1 ORDER BY fecha_evento DESC";
    $result = $conn->query($sql);
    $data['eventos'] = [];
    while($row = $result->fetch_assoc()) {
        $data['eventos'][] = $row;
    }
    
    // 7. Cargar otros cobros
    $sql = "SELECT * FROM otros_cobros ORDER BY fecha DESC";
    $result = $conn->query($sql);
    $data['otros_cobros'] = [];
    while($row = $result->fetch_assoc()) {
        $data['otros_cobros'][] = $row;
    }
    
    return $data;
}

// Enviar datos como JSON
header('Content-Type: application/json');
echo json_encode(cargarTodo());

$conn->close();
?>