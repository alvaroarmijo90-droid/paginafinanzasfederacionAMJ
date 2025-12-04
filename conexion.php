<?php
// Conexión a la base de datos
$host = "localhost";
$user = "root";
$pass = "";           // Vacío por defecto en XAMPP
$db   = "federacion_estudiantil";

// Crear conexión
$conn = new mysqli($host, $user, $pass, $db);

// Verificar conexión
if ($conn->connect_error) {
    die("Error de conexión: " . $conn->connect_error);
}

// Configurar UTF-8
$conn->set_charset("utf8");
?>