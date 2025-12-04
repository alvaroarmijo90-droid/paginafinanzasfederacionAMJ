-- phpMyAdmin SQL Dump
-- version 5.2.1
-- https://www.phpmyadmin.net/
--
-- Servidor: 127.0.0.1
-- Tiempo de generación: 04-12-2025 a las 14:00:03
-- Versión del servidor: 10.4.32-MariaDB
-- Versión de PHP: 8.0.30

SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
START TRANSACTION;
SET time_zone = "+00:00";


/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!40101 SET NAMES utf8mb4 */;

--
-- Base de datos: `federacion_estudiantil`
--

DELIMITER $$
--
-- Procedimientos
--
CREATE DEFINER=`root`@`localhost` PROCEDURE `actualizar_dinero_final` ()   BEGIN
    DECLARE v_dinero_inicial DECIMAL(15,2);
    DECLARE v_total_aportes DECIMAL(15,2);
    DECLARE v_total_gastos DECIMAL(15,2);
    DECLARE v_dinero_final DECIMAL(15,2);
    
    -- Obtener valores
    SET v_dinero_inicial = (SELECT valor FROM configuracion WHERE clave = 'dineroInicial');
    SET v_total_aportes = (SELECT valor FROM configuracion WHERE clave = 'totalAportesEstudiantes');
    SET v_total_gastos = (SELECT valor FROM configuracion WHERE clave = 'totalGastos');
    
    -- Calcular
    SET v_dinero_final = v_dinero_inicial + v_total_aportes - v_total_gastos;
    
    -- Actualizar
    UPDATE configuracion SET valor = v_dinero_final WHERE clave = 'dineroFinal';
END$$

CREATE DEFINER=`root`@`localhost` PROCEDURE `registrar_gasto_completo` (IN `p_categoria` VARCHAR(50), IN `p_monto` DECIMAL(15,2), IN `p_fecha` DATE, IN `p_descripcion` TEXT)   BEGIN
    -- Insertar gasto
    INSERT INTO gastos (categoria, monto, fecha, descripcion)
    VALUES (p_categoria, p_monto, p_fecha, p_descripcion);
    
    -- Actualizar total de gastos
    UPDATE configuracion 
    SET valor = valor + p_monto 
    WHERE clave = 'totalGastos';
    
    -- Actualizar dinero final
    CALL actualizar_dinero_final();
END$$

CREATE DEFINER=`root`@`localhost` PROCEDURE `registrar_pago_estudiante` (IN `p_curso_id` INT, IN `p_numero_estudiante` INT, IN `p_anio` YEAR, IN `p_monto` DECIMAL(10,2), IN `p_fecha` DATE)   BEGIN
    DECLARE v_estudiante_id INT;
    
    -- Buscar estudiante
    SELECT id INTO v_estudiante_id 
    FROM estudiantes 
    WHERE curso_id = p_curso_id AND numero_estudiante = p_numero_estudiante;
    
    IF v_estudiante_id IS NOT NULL THEN
        -- Actualizar según el año
        IF p_anio = 2026 THEN
            UPDATE estudiantes 
            SET monto_2026 = p_monto,
                fecha_pago_2026 = p_fecha,
                pagado_2026 = TRUE,
                actualizado = CURRENT_TIMESTAMP
            WHERE id = v_estudiante_id;
        ELSEIF p_anio = 2027 THEN
            UPDATE estudiantes 
            SET monto_2027 = p_monto,
                fecha_pago_2027 = p_fecha,
                pagado_2027 = TRUE,
                actualizado = CURRENT_TIMESTAMP
            WHERE id = v_estudiante_id;
        END IF;
        
        -- Actualizar total de aportes
        UPDATE configuracion 
        SET valor = valor + p_monto 
        WHERE clave = 'totalAportesEstudiantes';
        
        -- Actualizar dinero final
        CALL actualizar_dinero_final();
    END IF;
END$$

--
-- Funciones
--
CREATE DEFINER=`root`@`localhost` FUNCTION `calcular_deuda_estudiante` (`p_estudiante_id` INT) RETURNS DECIMAL(10,2) DETERMINISTIC READS SQL DATA BEGIN
    DECLARE v_monto_requerido_2026 DECIMAL(10,2);
    DECLARE v_monto_requerido_2027 DECIMAL(10,2);
    DECLARE v_monto_pagado_2026 DECIMAL(10,2);
    DECLARE v_monto_pagado_2027 DECIMAL(10,2);
    DECLARE v_deuda_total DECIMAL(10,2);
    
    -- Obtener montos del curso
    SELECT c.monto_2026, c.monto_2027, 
           e.monto_2026, e.monto_2027
    INTO v_monto_requerido_2026, v_monto_requerido_2027,
         v_monto_pagado_2026, v_monto_pagado_2027
    FROM estudiantes e
    JOIN cursos c ON e.curso_id = c.id
    WHERE e.id = p_estudiante_id;
    
    -- Calcular deuda
    SET v_deuda_total = 0;
    
    IF v_monto_pagado_2026 < v_monto_requerido_2026 THEN
        SET v_deuda_total = v_deuda_total + (v_monto_requerido_2026 - v_monto_pagado_2026);
    END IF;
    
    IF v_monto_pagado_2027 < v_monto_requerido_2027 THEN
        SET v_deuda_total = v_deuda_total + (v_monto_requerido_2027 - v_monto_pagado_2027);
    END IF;
    
    RETURN v_deuda_total;
END$$

CREATE DEFINER=`root`@`localhost` FUNCTION `verificar_login` (`p_username` VARCHAR(50), `p_password` VARCHAR(255)) RETURNS TINYINT(1) DETERMINISTIC BEGIN
    DECLARE v_password_hash VARCHAR(255);
    DECLARE v_result BOOLEAN DEFAULT FALSE;
    
    -- Obtener hash almacenado
    SELECT password_hash INTO v_password_hash
    FROM usuarios 
    WHERE username = p_username AND activo = TRUE;
    
    -- Verificar (comparar con SHA-256)
    IF v_password_hash IS NOT NULL AND v_password_hash = SHA2(p_password, 256) THEN
        SET v_result = TRUE;
        
        -- Actualizar último login
        UPDATE usuarios 
        SET ultimo_login = CURRENT_TIMESTAMP 
        WHERE username = p_username;
    END IF;
    
    RETURN v_result;
END$$

DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `aportes`
--

CREATE TABLE `aportes` (
  `id` int(11) NOT NULL,
  `curso_id` int(11) DEFAULT NULL,
  `anio` year(4) DEFAULT NULL,
  `monto_total` decimal(15,2) NOT NULL,
  `estudiantes_pagaron` int(11) DEFAULT 1,
  `concepto` text DEFAULT NULL,
  `fecha_registro` date NOT NULL,
  `fecha_pago` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `casilleros`
--

CREATE TABLE `casilleros` (
  `id` int(11) NOT NULL,
  `numero` int(11) NOT NULL CHECK (`numero` between 1 and 36),
  `estudiante_asignado` varchar(200) DEFAULT NULL,
  `total_pagado` decimal(15,2) DEFAULT 0.00,
  `historial_meses_2026` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL CHECK (json_valid(`historial_meses_2026`)),
  `historial_meses_2027` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL CHECK (json_valid(`historial_meses_2027`)),
  `pagos_detalle` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL CHECK (json_valid(`pagos_detalle`)),
  `activo` tinyint(1) DEFAULT 1,
  `ultimo_pago` date DEFAULT NULL,
  `creado` timestamp NOT NULL DEFAULT current_timestamp(),
  `actualizado` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `casilleros`
--

INSERT INTO `casilleros` (`id`, `numero`, `estudiante_asignado`, `total_pagado`, `historial_meses_2026`, `historial_meses_2027`, `pagos_detalle`, `activo`, `ultimo_pago`, `creado`, `actualizado`) VALUES
(1, 1, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(2, 2, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(3, 3, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(4, 4, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(5, 5, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(6, 6, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(7, 7, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(8, 8, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(9, 9, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(10, 10, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(11, 11, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(12, 12, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(13, 13, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(14, 14, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(15, 15, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(16, 16, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(17, 17, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(18, 18, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(19, 19, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(20, 20, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(21, 21, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(22, 22, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(23, 23, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(24, 24, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(25, 25, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(26, 26, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(27, 27, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(28, 28, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(29, 29, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(30, 30, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(31, 31, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(32, 32, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(33, 33, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(34, 34, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(35, 35, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(36, 36, NULL, 0.00, '[]', '[]', '[]', 1, NULL, '2025-12-04 12:57:55', '2025-12-04 12:57:55');

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `configuracion`
--

CREATE TABLE `configuracion` (
  `id` int(11) NOT NULL,
  `clave` varchar(100) NOT NULL,
  `valor` decimal(15,2) DEFAULT 0.00,
  `descripcion` text DEFAULT NULL,
  `actualizado` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `configuracion`
--

INSERT INTO `configuracion` (`id`, `clave`, `valor`, `descripcion`, `actualizado`) VALUES
(1, 'totalAportesEstudiantes', 810.00, 'Suma total de aportes de estudiantes', '2025-12-04 12:57:55'),
(2, 'totalGastos', 0.00, 'Total de gastos registrados', '2025-12-04 12:57:54'),
(3, 'dineroInicial', 0.00, 'Dinero inicial en caja', '2025-12-04 12:57:54'),
(4, 'dineroFinal', 810.00, 'Dinero final en caja', '2025-12-04 12:57:55'),
(5, 'totalIngresosCaja', 0.00, 'Total de ingresos en caja', '2025-12-04 12:57:54'),
(6, 'totalEgresosCaja', 0.00, 'Total de egresos en caja', '2025-12-04 12:57:54'),
(7, 'totalOtrosCobros', 0.00, 'Total de otros cobros', '2025-12-04 12:57:54'),
(8, 'isAdmin', 0.00, '¿Está activo el modo administrador? (0=No, 1=Si)', '2025-12-04 12:57:54');

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `cursos`
--

CREATE TABLE `cursos` (
  `id` int(11) NOT NULL,
  `nombre_curso` varchar(100) NOT NULL,
  `monto_2026` decimal(10,2) DEFAULT 50.00,
  `monto_2027` decimal(10,2) DEFAULT 50.00,
  `cantidad_estudiantes` int(11) DEFAULT 45,
  `activo` tinyint(1) DEFAULT 1,
  `creado` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `cursos`
--

INSERT INTO `cursos` (`id`, `nombre_curso`, `monto_2026`, `monto_2027`, `cantidad_estudiantes`, `activo`, `creado`) VALUES
(1, '1. No se sabe', 200.00, 70.00, 45, 1, '2025-12-04 12:57:54'),
(2, '1. No se sabe (2)', 200.00, 70.00, 45, 1, '2025-12-04 12:57:54'),
(3, '1. No se sabe (3)', 200.00, 70.00, 45, 1, '2025-12-04 12:57:54'),
(4, '2. INICIAL', 70.00, 60.00, 45, 1, '2025-12-04 12:57:54'),
(5, '2. PRIMARIA', 70.00, 60.00, 45, 1, '2025-12-04 12:57:54'),
(6, '2. CIENCIAS SOCIALES', 70.00, 60.00, 45, 1, '2025-12-04 12:57:54'),
(7, '3. INICIAL', 60.00, 50.00, 45, 1, '2025-12-04 12:57:54'),
(8, '3. PRIMARIA', 60.00, 50.00, 45, 1, '2025-12-04 12:57:54'),
(9, '3. INGLES', 60.00, 50.00, 45, 1, '2025-12-04 12:57:54'),
(10, '4. INICIAL', 50.00, 50.00, 45, 1, '2025-12-04 12:57:54'),
(11, '4. PRIMARIA', 50.00, 50.00, 45, 1, '2025-12-04 12:57:54'),
(12, '5. INICIAL', 50.00, 50.00, 45, 1, '2025-12-04 12:57:54'),
(13, '5. PRIMARIA', 50.00, 50.00, 45, 1, '2025-12-04 12:57:54');

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `estudiantes`
--

CREATE TABLE `estudiantes` (
  `id` int(11) NOT NULL,
  `curso_id` int(11) NOT NULL,
  `numero_estudiante` int(11) DEFAULT 1,
  `nombre` varchar(200) DEFAULT 'Nuevo Estudiante',
  `monto_2026` decimal(10,2) DEFAULT 0.00,
  `fecha_pago_2026` date DEFAULT NULL,
  `pagado_2026` tinyint(1) DEFAULT 0,
  `monto_2027` decimal(10,2) DEFAULT 0.00,
  `fecha_pago_2027` date DEFAULT NULL,
  `pagado_2027` tinyint(1) DEFAULT 0,
  `activo` tinyint(1) DEFAULT 1,
  `creado` timestamp NOT NULL DEFAULT current_timestamp(),
  `actualizado` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `estudiantes`
--

INSERT INTO `estudiantes` (`id`, `curso_id`, `numero_estudiante`, `nombre`, `monto_2026`, `fecha_pago_2026`, `pagado_2026`, `monto_2027`, `fecha_pago_2027`, `pagado_2027`, `activo`, `creado`, `actualizado`) VALUES
(1, 1, 1, 'Estudiante 1', 200.00, '2025-12-04', 1, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:55'),
(2, 1, 2, 'Estudiante 2', 200.00, '2025-12-04', 1, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:55'),
(3, 1, 3, 'Estudiante 3', 200.00, '2025-12-04', 1, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:55'),
(4, 1, 4, 'Estudiante 4', 0.00, NULL, 0, 70.00, '2025-12-04', 1, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:55'),
(5, 1, 5, 'Estudiante 5', 0.00, NULL, 0, 70.00, '2025-12-04', 1, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:55'),
(6, 1, 6, 'Estudiante 6', 0.00, NULL, 0, 70.00, '2025-12-04', 1, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:55'),
(7, 1, 7, 'Estudiante 7', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(8, 1, 8, 'Estudiante 8', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(9, 1, 9, 'Estudiante 9', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(10, 1, 10, 'Estudiante 10', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(11, 1, 11, 'Estudiante 11', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(12, 1, 12, 'Estudiante 12', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(13, 1, 13, 'Estudiante 13', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(14, 1, 14, 'Estudiante 14', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(15, 1, 15, 'Estudiante 15', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(16, 1, 16, 'Estudiante 16', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(17, 1, 17, 'Estudiante 17', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(18, 1, 18, 'Estudiante 18', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(19, 1, 19, 'Estudiante 19', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(20, 1, 20, 'Estudiante 20', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(21, 1, 21, 'Estudiante 21', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(22, 1, 22, 'Estudiante 22', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(23, 1, 23, 'Estudiante 23', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(24, 1, 24, 'Estudiante 24', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(25, 1, 25, 'Estudiante 25', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(26, 1, 26, 'Estudiante 26', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(27, 1, 27, 'Estudiante 27', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(28, 1, 28, 'Estudiante 28', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(29, 1, 29, 'Estudiante 29', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(30, 1, 30, 'Estudiante 30', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(31, 1, 31, 'Estudiante 31', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(32, 1, 32, 'Estudiante 32', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(33, 1, 33, 'Estudiante 33', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(34, 1, 34, 'Estudiante 34', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(35, 1, 35, 'Estudiante 35', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(36, 1, 36, 'Estudiante 36', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(37, 1, 37, 'Estudiante 37', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(38, 1, 38, 'Estudiante 38', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(39, 1, 39, 'Estudiante 39', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(40, 1, 40, 'Estudiante 40', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(41, 1, 41, 'Estudiante 41', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(42, 1, 42, 'Estudiante 42', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(43, 1, 43, 'Estudiante 43', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(44, 1, 44, 'Estudiante 44', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(45, 1, 45, 'Estudiante 45', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(46, 2, 1, 'Estudiante 1', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(47, 2, 2, 'Estudiante 2', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(48, 2, 3, 'Estudiante 3', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(49, 2, 4, 'Estudiante 4', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(50, 2, 5, 'Estudiante 5', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(51, 2, 6, 'Estudiante 6', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(52, 2, 7, 'Estudiante 7', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(53, 2, 8, 'Estudiante 8', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(54, 2, 9, 'Estudiante 9', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(55, 2, 10, 'Estudiante 10', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(56, 2, 11, 'Estudiante 11', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(57, 2, 12, 'Estudiante 12', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(58, 2, 13, 'Estudiante 13', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(59, 2, 14, 'Estudiante 14', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(60, 2, 15, 'Estudiante 15', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(61, 2, 16, 'Estudiante 16', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(62, 2, 17, 'Estudiante 17', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(63, 2, 18, 'Estudiante 18', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(64, 2, 19, 'Estudiante 19', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(65, 2, 20, 'Estudiante 20', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(66, 2, 21, 'Estudiante 21', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(67, 2, 22, 'Estudiante 22', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(68, 2, 23, 'Estudiante 23', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(69, 2, 24, 'Estudiante 24', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(70, 2, 25, 'Estudiante 25', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(71, 2, 26, 'Estudiante 26', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(72, 2, 27, 'Estudiante 27', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(73, 2, 28, 'Estudiante 28', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(74, 2, 29, 'Estudiante 29', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(75, 2, 30, 'Estudiante 30', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(76, 2, 31, 'Estudiante 31', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(77, 2, 32, 'Estudiante 32', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(78, 2, 33, 'Estudiante 33', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(79, 2, 34, 'Estudiante 34', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(80, 2, 35, 'Estudiante 35', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(81, 2, 36, 'Estudiante 36', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(82, 2, 37, 'Estudiante 37', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(83, 2, 38, 'Estudiante 38', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(84, 2, 39, 'Estudiante 39', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(85, 2, 40, 'Estudiante 40', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(86, 2, 41, 'Estudiante 41', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(87, 2, 42, 'Estudiante 42', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(88, 2, 43, 'Estudiante 43', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(89, 2, 44, 'Estudiante 44', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(90, 2, 45, 'Estudiante 45', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(91, 3, 1, 'Estudiante 1', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(92, 3, 2, 'Estudiante 2', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(93, 3, 3, 'Estudiante 3', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(94, 3, 4, 'Estudiante 4', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(95, 3, 5, 'Estudiante 5', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(96, 3, 6, 'Estudiante 6', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(97, 3, 7, 'Estudiante 7', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(98, 3, 8, 'Estudiante 8', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(99, 3, 9, 'Estudiante 9', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(100, 3, 10, 'Estudiante 10', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(101, 3, 11, 'Estudiante 11', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(102, 3, 12, 'Estudiante 12', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(103, 3, 13, 'Estudiante 13', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(104, 3, 14, 'Estudiante 14', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(105, 3, 15, 'Estudiante 15', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(106, 3, 16, 'Estudiante 16', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(107, 3, 17, 'Estudiante 17', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(108, 3, 18, 'Estudiante 18', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(109, 3, 19, 'Estudiante 19', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(110, 3, 20, 'Estudiante 20', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(111, 3, 21, 'Estudiante 21', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(112, 3, 22, 'Estudiante 22', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(113, 3, 23, 'Estudiante 23', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(114, 3, 24, 'Estudiante 24', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(115, 3, 25, 'Estudiante 25', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(116, 3, 26, 'Estudiante 26', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(117, 3, 27, 'Estudiante 27', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(118, 3, 28, 'Estudiante 28', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(119, 3, 29, 'Estudiante 29', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(120, 3, 30, 'Estudiante 30', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(121, 3, 31, 'Estudiante 31', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(122, 3, 32, 'Estudiante 32', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(123, 3, 33, 'Estudiante 33', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(124, 3, 34, 'Estudiante 34', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(125, 3, 35, 'Estudiante 35', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(126, 3, 36, 'Estudiante 36', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(127, 3, 37, 'Estudiante 37', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(128, 3, 38, 'Estudiante 38', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(129, 3, 39, 'Estudiante 39', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(130, 3, 40, 'Estudiante 40', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(131, 3, 41, 'Estudiante 41', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(132, 3, 42, 'Estudiante 42', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(133, 3, 43, 'Estudiante 43', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(134, 3, 44, 'Estudiante 44', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(135, 3, 45, 'Estudiante 45', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(136, 6, 1, 'Estudiante 1', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(137, 6, 2, 'Estudiante 2', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(138, 6, 3, 'Estudiante 3', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(139, 6, 4, 'Estudiante 4', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(140, 6, 5, 'Estudiante 5', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(141, 6, 6, 'Estudiante 6', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(142, 6, 7, 'Estudiante 7', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(143, 6, 8, 'Estudiante 8', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(144, 6, 9, 'Estudiante 9', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(145, 6, 10, 'Estudiante 10', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(146, 6, 11, 'Estudiante 11', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(147, 6, 12, 'Estudiante 12', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(148, 6, 13, 'Estudiante 13', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(149, 6, 14, 'Estudiante 14', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(150, 6, 15, 'Estudiante 15', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(151, 6, 16, 'Estudiante 16', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(152, 6, 17, 'Estudiante 17', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(153, 6, 18, 'Estudiante 18', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(154, 6, 19, 'Estudiante 19', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(155, 6, 20, 'Estudiante 20', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(156, 6, 21, 'Estudiante 21', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(157, 6, 22, 'Estudiante 22', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(158, 6, 23, 'Estudiante 23', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(159, 6, 24, 'Estudiante 24', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(160, 6, 25, 'Estudiante 25', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(161, 6, 26, 'Estudiante 26', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(162, 6, 27, 'Estudiante 27', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(163, 6, 28, 'Estudiante 28', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(164, 6, 29, 'Estudiante 29', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(165, 6, 30, 'Estudiante 30', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(166, 6, 31, 'Estudiante 31', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(167, 6, 32, 'Estudiante 32', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(168, 6, 33, 'Estudiante 33', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(169, 6, 34, 'Estudiante 34', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(170, 6, 35, 'Estudiante 35', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(171, 6, 36, 'Estudiante 36', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(172, 6, 37, 'Estudiante 37', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(173, 6, 38, 'Estudiante 38', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(174, 6, 39, 'Estudiante 39', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(175, 6, 40, 'Estudiante 40', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(176, 6, 41, 'Estudiante 41', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(177, 6, 42, 'Estudiante 42', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(178, 6, 43, 'Estudiante 43', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(179, 6, 44, 'Estudiante 44', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(180, 6, 45, 'Estudiante 45', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(181, 4, 1, 'Estudiante 1', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(182, 4, 2, 'Estudiante 2', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(183, 4, 3, 'Estudiante 3', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(184, 4, 4, 'Estudiante 4', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(185, 4, 5, 'Estudiante 5', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(186, 4, 6, 'Estudiante 6', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(187, 4, 7, 'Estudiante 7', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(188, 4, 8, 'Estudiante 8', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(189, 4, 9, 'Estudiante 9', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(190, 4, 10, 'Estudiante 10', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(191, 4, 11, 'Estudiante 11', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(192, 4, 12, 'Estudiante 12', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(193, 4, 13, 'Estudiante 13', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(194, 4, 14, 'Estudiante 14', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(195, 4, 15, 'Estudiante 15', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(196, 4, 16, 'Estudiante 16', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(197, 4, 17, 'Estudiante 17', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(198, 4, 18, 'Estudiante 18', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(199, 4, 19, 'Estudiante 19', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(200, 4, 20, 'Estudiante 20', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(201, 4, 21, 'Estudiante 21', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(202, 4, 22, 'Estudiante 22', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(203, 4, 23, 'Estudiante 23', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(204, 4, 24, 'Estudiante 24', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(205, 4, 25, 'Estudiante 25', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(206, 4, 26, 'Estudiante 26', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(207, 4, 27, 'Estudiante 27', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(208, 4, 28, 'Estudiante 28', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(209, 4, 29, 'Estudiante 29', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(210, 4, 30, 'Estudiante 30', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(211, 4, 31, 'Estudiante 31', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(212, 4, 32, 'Estudiante 32', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(213, 4, 33, 'Estudiante 33', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(214, 4, 34, 'Estudiante 34', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(215, 4, 35, 'Estudiante 35', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(216, 4, 36, 'Estudiante 36', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(217, 4, 37, 'Estudiante 37', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(218, 4, 38, 'Estudiante 38', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(219, 4, 39, 'Estudiante 39', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(220, 4, 40, 'Estudiante 40', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(221, 4, 41, 'Estudiante 41', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(222, 4, 42, 'Estudiante 42', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(223, 4, 43, 'Estudiante 43', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(224, 4, 44, 'Estudiante 44', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(225, 4, 45, 'Estudiante 45', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(226, 5, 1, 'Estudiante 1', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(227, 5, 2, 'Estudiante 2', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(228, 5, 3, 'Estudiante 3', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(229, 5, 4, 'Estudiante 4', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(230, 5, 5, 'Estudiante 5', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(231, 5, 6, 'Estudiante 6', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(232, 5, 7, 'Estudiante 7', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(233, 5, 8, 'Estudiante 8', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(234, 5, 9, 'Estudiante 9', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(235, 5, 10, 'Estudiante 10', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(236, 5, 11, 'Estudiante 11', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(237, 5, 12, 'Estudiante 12', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(238, 5, 13, 'Estudiante 13', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(239, 5, 14, 'Estudiante 14', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(240, 5, 15, 'Estudiante 15', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(241, 5, 16, 'Estudiante 16', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(242, 5, 17, 'Estudiante 17', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(243, 5, 18, 'Estudiante 18', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(244, 5, 19, 'Estudiante 19', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(245, 5, 20, 'Estudiante 20', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(246, 5, 21, 'Estudiante 21', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(247, 5, 22, 'Estudiante 22', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(248, 5, 23, 'Estudiante 23', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(249, 5, 24, 'Estudiante 24', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(250, 5, 25, 'Estudiante 25', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(251, 5, 26, 'Estudiante 26', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(252, 5, 27, 'Estudiante 27', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(253, 5, 28, 'Estudiante 28', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(254, 5, 29, 'Estudiante 29', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(255, 5, 30, 'Estudiante 30', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(256, 5, 31, 'Estudiante 31', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(257, 5, 32, 'Estudiante 32', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(258, 5, 33, 'Estudiante 33', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(259, 5, 34, 'Estudiante 34', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(260, 5, 35, 'Estudiante 35', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(261, 5, 36, 'Estudiante 36', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(262, 5, 37, 'Estudiante 37', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(263, 5, 38, 'Estudiante 38', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(264, 5, 39, 'Estudiante 39', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(265, 5, 40, 'Estudiante 40', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(266, 5, 41, 'Estudiante 41', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(267, 5, 42, 'Estudiante 42', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(268, 5, 43, 'Estudiante 43', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(269, 5, 44, 'Estudiante 44', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(270, 5, 45, 'Estudiante 45', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(271, 9, 1, 'Estudiante 1', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(272, 9, 2, 'Estudiante 2', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(273, 9, 3, 'Estudiante 3', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(274, 9, 4, 'Estudiante 4', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(275, 9, 5, 'Estudiante 5', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(276, 9, 6, 'Estudiante 6', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(277, 9, 7, 'Estudiante 7', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(278, 9, 8, 'Estudiante 8', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(279, 9, 9, 'Estudiante 9', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(280, 9, 10, 'Estudiante 10', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(281, 9, 11, 'Estudiante 11', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(282, 9, 12, 'Estudiante 12', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(283, 9, 13, 'Estudiante 13', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(284, 9, 14, 'Estudiante 14', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(285, 9, 15, 'Estudiante 15', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(286, 9, 16, 'Estudiante 16', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(287, 9, 17, 'Estudiante 17', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(288, 9, 18, 'Estudiante 18', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(289, 9, 19, 'Estudiante 19', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(290, 9, 20, 'Estudiante 20', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(291, 9, 21, 'Estudiante 21', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(292, 9, 22, 'Estudiante 22', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(293, 9, 23, 'Estudiante 23', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(294, 9, 24, 'Estudiante 24', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(295, 9, 25, 'Estudiante 25', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(296, 9, 26, 'Estudiante 26', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(297, 9, 27, 'Estudiante 27', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(298, 9, 28, 'Estudiante 28', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(299, 9, 29, 'Estudiante 29', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(300, 9, 30, 'Estudiante 30', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(301, 9, 31, 'Estudiante 31', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(302, 9, 32, 'Estudiante 32', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(303, 9, 33, 'Estudiante 33', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(304, 9, 34, 'Estudiante 34', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(305, 9, 35, 'Estudiante 35', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(306, 9, 36, 'Estudiante 36', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(307, 9, 37, 'Estudiante 37', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(308, 9, 38, 'Estudiante 38', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(309, 9, 39, 'Estudiante 39', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(310, 9, 40, 'Estudiante 40', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(311, 9, 41, 'Estudiante 41', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(312, 9, 42, 'Estudiante 42', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(313, 9, 43, 'Estudiante 43', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(314, 9, 44, 'Estudiante 44', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(315, 9, 45, 'Estudiante 45', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(316, 7, 1, 'Estudiante 1', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(317, 7, 2, 'Estudiante 2', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(318, 7, 3, 'Estudiante 3', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(319, 7, 4, 'Estudiante 4', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(320, 7, 5, 'Estudiante 5', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(321, 7, 6, 'Estudiante 6', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(322, 7, 7, 'Estudiante 7', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(323, 7, 8, 'Estudiante 8', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(324, 7, 9, 'Estudiante 9', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(325, 7, 10, 'Estudiante 10', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(326, 7, 11, 'Estudiante 11', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(327, 7, 12, 'Estudiante 12', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(328, 7, 13, 'Estudiante 13', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(329, 7, 14, 'Estudiante 14', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(330, 7, 15, 'Estudiante 15', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(331, 7, 16, 'Estudiante 16', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(332, 7, 17, 'Estudiante 17', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(333, 7, 18, 'Estudiante 18', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(334, 7, 19, 'Estudiante 19', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(335, 7, 20, 'Estudiante 20', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(336, 7, 21, 'Estudiante 21', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(337, 7, 22, 'Estudiante 22', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(338, 7, 23, 'Estudiante 23', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(339, 7, 24, 'Estudiante 24', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(340, 7, 25, 'Estudiante 25', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(341, 7, 26, 'Estudiante 26', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(342, 7, 27, 'Estudiante 27', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(343, 7, 28, 'Estudiante 28', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(344, 7, 29, 'Estudiante 29', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(345, 7, 30, 'Estudiante 30', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(346, 7, 31, 'Estudiante 31', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(347, 7, 32, 'Estudiante 32', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(348, 7, 33, 'Estudiante 33', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(349, 7, 34, 'Estudiante 34', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(350, 7, 35, 'Estudiante 35', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(351, 7, 36, 'Estudiante 36', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(352, 7, 37, 'Estudiante 37', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(353, 7, 38, 'Estudiante 38', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(354, 7, 39, 'Estudiante 39', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(355, 7, 40, 'Estudiante 40', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(356, 7, 41, 'Estudiante 41', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(357, 7, 42, 'Estudiante 42', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(358, 7, 43, 'Estudiante 43', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(359, 7, 44, 'Estudiante 44', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(360, 7, 45, 'Estudiante 45', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(361, 8, 1, 'Estudiante 1', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(362, 8, 2, 'Estudiante 2', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(363, 8, 3, 'Estudiante 3', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(364, 8, 4, 'Estudiante 4', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(365, 8, 5, 'Estudiante 5', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(366, 8, 6, 'Estudiante 6', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(367, 8, 7, 'Estudiante 7', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(368, 8, 8, 'Estudiante 8', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(369, 8, 9, 'Estudiante 9', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(370, 8, 10, 'Estudiante 10', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(371, 8, 11, 'Estudiante 11', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(372, 8, 12, 'Estudiante 12', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(373, 8, 13, 'Estudiante 13', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(374, 8, 14, 'Estudiante 14', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(375, 8, 15, 'Estudiante 15', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(376, 8, 16, 'Estudiante 16', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(377, 8, 17, 'Estudiante 17', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(378, 8, 18, 'Estudiante 18', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(379, 8, 19, 'Estudiante 19', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(380, 8, 20, 'Estudiante 20', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(381, 8, 21, 'Estudiante 21', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(382, 8, 22, 'Estudiante 22', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(383, 8, 23, 'Estudiante 23', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(384, 8, 24, 'Estudiante 24', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(385, 8, 25, 'Estudiante 25', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(386, 8, 26, 'Estudiante 26', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(387, 8, 27, 'Estudiante 27', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(388, 8, 28, 'Estudiante 28', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(389, 8, 29, 'Estudiante 29', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(390, 8, 30, 'Estudiante 30', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(391, 8, 31, 'Estudiante 31', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(392, 8, 32, 'Estudiante 32', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(393, 8, 33, 'Estudiante 33', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(394, 8, 34, 'Estudiante 34', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(395, 8, 35, 'Estudiante 35', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(396, 8, 36, 'Estudiante 36', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(397, 8, 37, 'Estudiante 37', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(398, 8, 38, 'Estudiante 38', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(399, 8, 39, 'Estudiante 39', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(400, 8, 40, 'Estudiante 40', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(401, 8, 41, 'Estudiante 41', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(402, 8, 42, 'Estudiante 42', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(403, 8, 43, 'Estudiante 43', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(404, 8, 44, 'Estudiante 44', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(405, 8, 45, 'Estudiante 45', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(406, 10, 1, 'Estudiante 1', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(407, 10, 2, 'Estudiante 2', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(408, 10, 3, 'Estudiante 3', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(409, 10, 4, 'Estudiante 4', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(410, 10, 5, 'Estudiante 5', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(411, 10, 6, 'Estudiante 6', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(412, 10, 7, 'Estudiante 7', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(413, 10, 8, 'Estudiante 8', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(414, 10, 9, 'Estudiante 9', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(415, 10, 10, 'Estudiante 10', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(416, 10, 11, 'Estudiante 11', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(417, 10, 12, 'Estudiante 12', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(418, 10, 13, 'Estudiante 13', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(419, 10, 14, 'Estudiante 14', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(420, 10, 15, 'Estudiante 15', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(421, 10, 16, 'Estudiante 16', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(422, 10, 17, 'Estudiante 17', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(423, 10, 18, 'Estudiante 18', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(424, 10, 19, 'Estudiante 19', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(425, 10, 20, 'Estudiante 20', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(426, 10, 21, 'Estudiante 21', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(427, 10, 22, 'Estudiante 22', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(428, 10, 23, 'Estudiante 23', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(429, 10, 24, 'Estudiante 24', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(430, 10, 25, 'Estudiante 25', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(431, 10, 26, 'Estudiante 26', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(432, 10, 27, 'Estudiante 27', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(433, 10, 28, 'Estudiante 28', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(434, 10, 29, 'Estudiante 29', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(435, 10, 30, 'Estudiante 30', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(436, 10, 31, 'Estudiante 31', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(437, 10, 32, 'Estudiante 32', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(438, 10, 33, 'Estudiante 33', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(439, 10, 34, 'Estudiante 34', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(440, 10, 35, 'Estudiante 35', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(441, 10, 36, 'Estudiante 36', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(442, 10, 37, 'Estudiante 37', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(443, 10, 38, 'Estudiante 38', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(444, 10, 39, 'Estudiante 39', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(445, 10, 40, 'Estudiante 40', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(446, 10, 41, 'Estudiante 41', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(447, 10, 42, 'Estudiante 42', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(448, 10, 43, 'Estudiante 43', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(449, 10, 44, 'Estudiante 44', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(450, 10, 45, 'Estudiante 45', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(451, 11, 1, 'Estudiante 1', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(452, 11, 2, 'Estudiante 2', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(453, 11, 3, 'Estudiante 3', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(454, 11, 4, 'Estudiante 4', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(455, 11, 5, 'Estudiante 5', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(456, 11, 6, 'Estudiante 6', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(457, 11, 7, 'Estudiante 7', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(458, 11, 8, 'Estudiante 8', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(459, 11, 9, 'Estudiante 9', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(460, 11, 10, 'Estudiante 10', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(461, 11, 11, 'Estudiante 11', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(462, 11, 12, 'Estudiante 12', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54');
INSERT INTO `estudiantes` (`id`, `curso_id`, `numero_estudiante`, `nombre`, `monto_2026`, `fecha_pago_2026`, `pagado_2026`, `monto_2027`, `fecha_pago_2027`, `pagado_2027`, `activo`, `creado`, `actualizado`) VALUES
(463, 11, 13, 'Estudiante 13', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(464, 11, 14, 'Estudiante 14', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(465, 11, 15, 'Estudiante 15', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(466, 11, 16, 'Estudiante 16', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(467, 11, 17, 'Estudiante 17', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(468, 11, 18, 'Estudiante 18', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(469, 11, 19, 'Estudiante 19', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(470, 11, 20, 'Estudiante 20', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(471, 11, 21, 'Estudiante 21', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(472, 11, 22, 'Estudiante 22', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(473, 11, 23, 'Estudiante 23', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(474, 11, 24, 'Estudiante 24', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(475, 11, 25, 'Estudiante 25', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(476, 11, 26, 'Estudiante 26', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(477, 11, 27, 'Estudiante 27', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(478, 11, 28, 'Estudiante 28', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(479, 11, 29, 'Estudiante 29', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(480, 11, 30, 'Estudiante 30', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(481, 11, 31, 'Estudiante 31', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(482, 11, 32, 'Estudiante 32', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(483, 11, 33, 'Estudiante 33', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(484, 11, 34, 'Estudiante 34', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(485, 11, 35, 'Estudiante 35', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(486, 11, 36, 'Estudiante 36', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(487, 11, 37, 'Estudiante 37', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(488, 11, 38, 'Estudiante 38', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(489, 11, 39, 'Estudiante 39', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(490, 11, 40, 'Estudiante 40', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(491, 11, 41, 'Estudiante 41', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(492, 11, 42, 'Estudiante 42', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(493, 11, 43, 'Estudiante 43', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(494, 11, 44, 'Estudiante 44', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(495, 11, 45, 'Estudiante 45', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(496, 12, 1, 'Estudiante 1', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(497, 12, 2, 'Estudiante 2', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(498, 12, 3, 'Estudiante 3', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(499, 12, 4, 'Estudiante 4', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(500, 12, 5, 'Estudiante 5', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(501, 12, 6, 'Estudiante 6', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(502, 12, 7, 'Estudiante 7', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(503, 12, 8, 'Estudiante 8', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(504, 12, 9, 'Estudiante 9', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(505, 12, 10, 'Estudiante 10', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(506, 12, 11, 'Estudiante 11', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(507, 12, 12, 'Estudiante 12', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(508, 12, 13, 'Estudiante 13', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(509, 12, 14, 'Estudiante 14', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(510, 12, 15, 'Estudiante 15', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(511, 12, 16, 'Estudiante 16', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(512, 12, 17, 'Estudiante 17', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(513, 12, 18, 'Estudiante 18', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(514, 12, 19, 'Estudiante 19', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(515, 12, 20, 'Estudiante 20', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(516, 12, 21, 'Estudiante 21', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(517, 12, 22, 'Estudiante 22', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(518, 12, 23, 'Estudiante 23', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(519, 12, 24, 'Estudiante 24', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(520, 12, 25, 'Estudiante 25', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(521, 12, 26, 'Estudiante 26', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(522, 12, 27, 'Estudiante 27', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(523, 12, 28, 'Estudiante 28', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(524, 12, 29, 'Estudiante 29', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(525, 12, 30, 'Estudiante 30', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(526, 12, 31, 'Estudiante 31', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(527, 12, 32, 'Estudiante 32', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(528, 12, 33, 'Estudiante 33', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(529, 12, 34, 'Estudiante 34', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(530, 12, 35, 'Estudiante 35', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(531, 12, 36, 'Estudiante 36', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(532, 12, 37, 'Estudiante 37', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(533, 12, 38, 'Estudiante 38', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(534, 12, 39, 'Estudiante 39', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(535, 12, 40, 'Estudiante 40', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(536, 12, 41, 'Estudiante 41', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(537, 12, 42, 'Estudiante 42', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(538, 12, 43, 'Estudiante 43', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:54', '2025-12-04 12:57:54'),
(539, 12, 44, 'Estudiante 44', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(540, 12, 45, 'Estudiante 45', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(541, 13, 1, 'Estudiante 1', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(542, 13, 2, 'Estudiante 2', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(543, 13, 3, 'Estudiante 3', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(544, 13, 4, 'Estudiante 4', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(545, 13, 5, 'Estudiante 5', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(546, 13, 6, 'Estudiante 6', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(547, 13, 7, 'Estudiante 7', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(548, 13, 8, 'Estudiante 8', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(549, 13, 9, 'Estudiante 9', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(550, 13, 10, 'Estudiante 10', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(551, 13, 11, 'Estudiante 11', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(552, 13, 12, 'Estudiante 12', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(553, 13, 13, 'Estudiante 13', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(554, 13, 14, 'Estudiante 14', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(555, 13, 15, 'Estudiante 15', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(556, 13, 16, 'Estudiante 16', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(557, 13, 17, 'Estudiante 17', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(558, 13, 18, 'Estudiante 18', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(559, 13, 19, 'Estudiante 19', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(560, 13, 20, 'Estudiante 20', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(561, 13, 21, 'Estudiante 21', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(562, 13, 22, 'Estudiante 22', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(563, 13, 23, 'Estudiante 23', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(564, 13, 24, 'Estudiante 24', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(565, 13, 25, 'Estudiante 25', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(566, 13, 26, 'Estudiante 26', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(567, 13, 27, 'Estudiante 27', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(568, 13, 28, 'Estudiante 28', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(569, 13, 29, 'Estudiante 29', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(570, 13, 30, 'Estudiante 30', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(571, 13, 31, 'Estudiante 31', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(572, 13, 32, 'Estudiante 32', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(573, 13, 33, 'Estudiante 33', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(574, 13, 34, 'Estudiante 34', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(575, 13, 35, 'Estudiante 35', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(576, 13, 36, 'Estudiante 36', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(577, 13, 37, 'Estudiante 37', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(578, 13, 38, 'Estudiante 38', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(579, 13, 39, 'Estudiante 39', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(580, 13, 40, 'Estudiante 40', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(581, 13, 41, 'Estudiante 41', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(582, 13, 42, 'Estudiante 42', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(583, 13, 43, 'Estudiante 43', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(584, 13, 44, 'Estudiante 44', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55'),
(585, 13, 45, 'Estudiante 45', 0.00, NULL, 0, 0.00, NULL, 0, 1, '2025-12-04 12:57:55', '2025-12-04 12:57:55');

--
-- Disparadores `estudiantes`
--
DELIMITER $$
CREATE TRIGGER `after_estudiante_update` AFTER UPDATE ON `estudiantes` FOR EACH ROW BEGIN
    -- Actualizar total de aportes
    UPDATE configuracion 
    SET valor = (
        SELECT SUM(monto_2026 + monto_2027) 
        FROM estudiantes 
        WHERE pagado_2026 = TRUE OR pagado_2027 = TRUE
    )
    WHERE clave = 'totalAportesEstudiantes';
    
    -- Actualizar dinero final
    CALL actualizar_dinero_final();
END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `eventos`
--

CREATE TABLE `eventos` (
  `id` int(11) NOT NULL,
  `titulo` varchar(255) NOT NULL,
  `descripcion` text NOT NULL,
  `fecha_evento` date NOT NULL,
  `lugar` varchar(255) DEFAULT NULL,
  `fotos_json` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL CHECK (json_valid(`fotos_json`)),
  `fecha_publicacion` date NOT NULL,
  `activo` tinyint(1) DEFAULT 1,
  `creado` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `gastos`
--

CREATE TABLE `gastos` (
  `id` int(11) NOT NULL,
  `categoria` varchar(50) NOT NULL,
  `monto` decimal(15,2) NOT NULL,
  `fecha` date NOT NULL,
  `descripcion` text DEFAULT NULL,
  `comprobante_nombre` varchar(255) DEFAULT NULL,
  `comprobante_tipo` varchar(50) DEFAULT NULL,
  `comprobante_datos` longtext DEFAULT NULL,
  `registrado_por` varchar(100) DEFAULT 'Sistema',
  `creado` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `gastos`
--

INSERT INTO `gastos` (`id`, `categoria`, `monto`, `fecha`, `descripcion`, `comprobante_nombre`, `comprobante_tipo`, `comprobante_datos`, `registrado_por`, `creado`) VALUES
(1, 'viajes', 150.00, '2025-12-04', 'Transporte para reunión', NULL, NULL, NULL, 'Sistema', '2025-12-04 12:57:55'),
(2, 'compras', 50.00, '2025-12-04', 'Material de oficina', NULL, NULL, NULL, 'Sistema', '2025-12-04 12:57:55');

--
-- Disparadores `gastos`
--
DELIMITER $$
CREATE TRIGGER `after_gasto_insert` AFTER INSERT ON `gastos` FOR EACH ROW BEGIN
    INSERT INTO log_actividad (accion, detalles)
    VALUES ('GASTO_REGISTRADO', 
            CONCAT('Categoría: ', NEW.categoria, 
                   ', Monto: ', NEW.monto, 
                   ', Fecha: ', NEW.fecha));
END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `log_actividad`
--

CREATE TABLE `log_actividad` (
  `id` int(11) NOT NULL,
  `usuario_id` int(11) DEFAULT NULL,
  `accion` varchar(100) NOT NULL,
  `detalles` text DEFAULT NULL,
  `ip_address` varchar(45) DEFAULT NULL,
  `user_agent` text DEFAULT NULL,
  `creado` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `log_actividad`
--

INSERT INTO `log_actividad` (`id`, `usuario_id`, `accion`, `detalles`, `ip_address`, `user_agent`, `creado`) VALUES
(1, NULL, 'MOVIMIENTO_INGRESO', 'Monto: 1000.00, Concepto: Dinero inicial en caja', NULL, NULL, '2025-12-04 12:57:55'),
(2, NULL, 'MOVIMIENTO_INGRESO', 'Monto: 500.00, Concepto: Primer aporte', NULL, NULL, '2025-12-04 12:57:55'),
(3, NULL, 'MOVIMIENTO_EGRESO', 'Monto: 200.00, Concepto: Compra materiales', NULL, NULL, '2025-12-04 12:57:55'),
(4, NULL, 'GASTO_REGISTRADO', 'Categoría: viajes, Monto: 150.00, Fecha: 2025-12-04', NULL, NULL, '2025-12-04 12:57:55'),
(5, NULL, 'GASTO_REGISTRADO', 'Categoría: compras, Monto: 50.00, Fecha: 2025-12-04', NULL, NULL, '2025-12-04 12:57:55');

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `movimientos_caja`
--

CREATE TABLE `movimientos_caja` (
  `id` int(11) NOT NULL,
  `tipo` enum('ingreso','egreso') NOT NULL,
  `monto` decimal(15,2) NOT NULL,
  `fecha` date NOT NULL,
  `concepto` text NOT NULL,
  `creado` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `movimientos_caja`
--

INSERT INTO `movimientos_caja` (`id`, `tipo`, `monto`, `fecha`, `concepto`, `creado`) VALUES
(1, 'ingreso', 1000.00, '2025-12-04', 'Dinero inicial en caja', '2025-12-04 12:57:55'),
(2, 'ingreso', 500.00, '2025-12-04', 'Primer aporte', '2025-12-04 12:57:55'),
(3, 'egreso', 200.00, '2025-12-04', 'Compra materiales', '2025-12-04 12:57:55');

--
-- Disparadores `movimientos_caja`
--
DELIMITER $$
CREATE TRIGGER `after_movimiento_insert` AFTER INSERT ON `movimientos_caja` FOR EACH ROW BEGIN
    INSERT INTO log_actividad (accion, detalles)
    VALUES (CONCAT('MOVIMIENTO_', UPPER(NEW.tipo)),
            CONCAT('Monto: ', NEW.monto, 
                   ', Concepto: ', LEFT(NEW.concepto, 100)));
END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `otros_cobros`
--

CREATE TABLE `otros_cobros` (
  `id` int(11) NOT NULL,
  `curso_nombre` varchar(100) DEFAULT NULL,
  `estudiante_nombre` varchar(200) DEFAULT NULL,
  `concepto` varchar(255) NOT NULL,
  `monto` decimal(15,2) NOT NULL,
  `fecha` date NOT NULL,
  `observaciones` text DEFAULT NULL,
  `creado` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `pagos_casilleros`
--

CREATE TABLE `pagos_casilleros` (
  `id` int(11) NOT NULL,
  `casillero_id` int(11) NOT NULL,
  `monto` decimal(10,2) NOT NULL,
  `fecha` date NOT NULL,
  `mes` int(11) DEFAULT NULL CHECK (`mes` between 1 and 12),
  `anio` year(4) NOT NULL,
  `estudiante` varchar(200) DEFAULT NULL,
  `creado` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `usuarios`
--

CREATE TABLE `usuarios` (
  `id` int(11) NOT NULL,
  `username` varchar(50) NOT NULL,
  `password_hash` varchar(255) NOT NULL,
  `tipo` enum('admin','observador') DEFAULT 'observador',
  `activo` tinyint(1) DEFAULT 1,
  `ultimo_login` timestamp NULL DEFAULT NULL,
  `creado` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `usuarios`
--

INSERT INTO `usuarios` (`id`, `username`, `password_hash`, `tipo`, `activo`, `ultimo_login`, `creado`) VALUES
(1, 'admin', '240be518fabd2724ddb6f04eeb1da5967448d7e831c08c8fa822809f74c720a9', 'admin', 1, NULL, '2025-12-04 12:57:55');

-- --------------------------------------------------------

--
-- Estructura Stand-in para la vista `vista_estado_caja`
-- (Véase abajo para la vista actual)
--
CREATE TABLE `vista_estado_caja` (
`dinero_inicial` decimal(15,2)
,`total_ingresos` decimal(37,2)
,`total_egresos` decimal(37,2)
,`total_casilleros` decimal(37,2)
,`total_gastos` decimal(37,2)
,`total_aportes` decimal(15,2)
);

-- --------------------------------------------------------

--
-- Estructura Stand-in para la vista `vista_resumen_cursos`
-- (Véase abajo para la vista actual)
--
CREATE TABLE `vista_resumen_cursos` (
`nombre_curso` varchar(100)
,`total_estudiantes` bigint(21)
,`pagaron_2026` bigint(21)
,`pagaron_2027` bigint(21)
,`total_2026` decimal(32,2)
,`total_2027` decimal(32,2)
,`total_general` decimal(33,2)
);

-- --------------------------------------------------------

--
-- Estructura Stand-in para la vista `vista_resumen_mensual`
-- (Véase abajo para la vista actual)
--
CREATE TABLE `vista_resumen_mensual` (
`anio` int(4)
,`mes` int(2)
,`ingresos` decimal(37,2)
,`egresos` decimal(37,2)
,`total_movimientos` bigint(21)
);

-- --------------------------------------------------------

--
-- Estructura Stand-in para la vista `vista_seguimiento_estudiantes`
-- (Véase abajo para la vista actual)
--
CREATE TABLE `vista_seguimiento_estudiantes` (
`nombre_curso` varchar(100)
,`numero_estudiante` int(11)
,`nombre` varchar(200)
,`monto_requerido_2026` decimal(10,2)
,`monto_pagado_2026` decimal(10,2)
,`fecha_pago_2026` date
,`pagado_2026` tinyint(1)
,`monto_requerido_2027` decimal(10,2)
,`monto_pagado_2027` decimal(10,2)
,`fecha_pago_2027` date
,`pagado_2027` tinyint(1)
,`total_pagado` decimal(11,2)
,`estado_general` varchar(9)
);

-- --------------------------------------------------------

--
-- Estructura para la vista `vista_estado_caja`
--
DROP TABLE IF EXISTS `vista_estado_caja`;

CREATE ALGORITHM=UNDEFINED DEFINER=`root`@`localhost` SQL SECURITY DEFINER VIEW `vista_estado_caja`  AS SELECT (select `configuracion`.`valor` from `configuracion` where `configuracion`.`clave` = 'dineroInicial') AS `dinero_inicial`, (select sum(`movimientos_caja`.`monto`) from `movimientos_caja` where `movimientos_caja`.`tipo` = 'ingreso') AS `total_ingresos`, (select sum(`movimientos_caja`.`monto`) from `movimientos_caja` where `movimientos_caja`.`tipo` = 'egreso') AS `total_egresos`, (select sum(`casilleros`.`total_pagado`) from `casilleros`) AS `total_casilleros`, (select sum(`gastos`.`monto`) from `gastos`) AS `total_gastos`, (select `configuracion`.`valor` from `configuracion` where `configuracion`.`clave` = 'totalAportesEstudiantes') AS `total_aportes` ;

-- --------------------------------------------------------

--
-- Estructura para la vista `vista_resumen_cursos`
--
DROP TABLE IF EXISTS `vista_resumen_cursos`;

CREATE ALGORITHM=UNDEFINED DEFINER=`root`@`localhost` SQL SECURITY DEFINER VIEW `vista_resumen_cursos`  AS SELECT `c`.`nombre_curso` AS `nombre_curso`, count(`e`.`id`) AS `total_estudiantes`, count(case when `e`.`pagado_2026` = 1 then 1 end) AS `pagaron_2026`, count(case when `e`.`pagado_2027` = 1 then 1 end) AS `pagaron_2027`, sum(case when `e`.`pagado_2026` = 1 then `e`.`monto_2026` else 0 end) AS `total_2026`, sum(case when `e`.`pagado_2027` = 1 then `e`.`monto_2027` else 0 end) AS `total_2027`, sum(case when `e`.`pagado_2026` = 1 then `e`.`monto_2026` else 0 end) + sum(case when `e`.`pagado_2027` = 1 then `e`.`monto_2027` else 0 end) AS `total_general` FROM (`cursos` `c` left join `estudiantes` `e` on(`c`.`id` = `e`.`curso_id`)) GROUP BY `c`.`id`, `c`.`nombre_curso` ;

-- --------------------------------------------------------

--
-- Estructura para la vista `vista_resumen_mensual`
--
DROP TABLE IF EXISTS `vista_resumen_mensual`;

CREATE ALGORITHM=UNDEFINED DEFINER=`root`@`localhost` SQL SECURITY DEFINER VIEW `vista_resumen_mensual`  AS SELECT year(`movimientos_caja`.`fecha`) AS `anio`, month(`movimientos_caja`.`fecha`) AS `mes`, sum(case when `movimientos_caja`.`tipo` = 'ingreso' then `movimientos_caja`.`monto` else 0 end) AS `ingresos`, sum(case when `movimientos_caja`.`tipo` = 'egreso' then `movimientos_caja`.`monto` else 0 end) AS `egresos`, count(0) AS `total_movimientos` FROM `movimientos_caja` GROUP BY year(`movimientos_caja`.`fecha`), month(`movimientos_caja`.`fecha`) ORDER BY year(`movimientos_caja`.`fecha`) DESC, month(`movimientos_caja`.`fecha`) DESC ;

-- --------------------------------------------------------

--
-- Estructura para la vista `vista_seguimiento_estudiantes`
--
DROP TABLE IF EXISTS `vista_seguimiento_estudiantes`;

CREATE ALGORITHM=UNDEFINED DEFINER=`root`@`localhost` SQL SECURITY DEFINER VIEW `vista_seguimiento_estudiantes`  AS SELECT `c`.`nombre_curso` AS `nombre_curso`, `e`.`numero_estudiante` AS `numero_estudiante`, `e`.`nombre` AS `nombre`, `c`.`monto_2026` AS `monto_requerido_2026`, `e`.`monto_2026` AS `monto_pagado_2026`, `e`.`fecha_pago_2026` AS `fecha_pago_2026`, `e`.`pagado_2026` AS `pagado_2026`, `c`.`monto_2027` AS `monto_requerido_2027`, `e`.`monto_2027` AS `monto_pagado_2027`, `e`.`fecha_pago_2027` AS `fecha_pago_2027`, `e`.`pagado_2027` AS `pagado_2027`, `e`.`monto_2026`+ `e`.`monto_2027` AS `total_pagado`, CASE WHEN `e`.`pagado_2026` = 1 AND `e`.`pagado_2027` = 1 THEN 'AL DÍA' WHEN `e`.`pagado_2026` = 0 AND `e`.`pagado_2027` = 0 THEN 'CON DEUDA' ELSE 'PARCIAL' END AS `estado_general` FROM (`estudiantes` `e` join `cursos` `c` on(`e`.`curso_id` = `c`.`id`)) WHERE `e`.`activo` = 1 ;

--
-- Índices para tablas volcadas
--

--
-- Indices de la tabla `aportes`
--
ALTER TABLE `aportes`
  ADD PRIMARY KEY (`id`),
  ADD KEY `curso_id` (`curso_id`);

--
-- Indices de la tabla `casilleros`
--
ALTER TABLE `casilleros`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `numero` (`numero`);

--
-- Indices de la tabla `configuracion`
--
ALTER TABLE `configuracion`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `clave` (`clave`);

--
-- Indices de la tabla `cursos`
--
ALTER TABLE `cursos`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `nombre_curso` (`nombre_curso`);

--
-- Indices de la tabla `estudiantes`
--
ALTER TABLE `estudiantes`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `idx_curso_estudiante` (`curso_id`,`numero_estudiante`),
  ADD KEY `idx_estudiantes_curso` (`curso_id`),
  ADD KEY `idx_estudiantes_pagos` (`pagado_2026`,`pagado_2027`);

--
-- Indices de la tabla `eventos`
--
ALTER TABLE `eventos`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_eventos_fecha` (`fecha_evento`);

--
-- Indices de la tabla `gastos`
--
ALTER TABLE `gastos`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_gastos_categoria` (`categoria`),
  ADD KEY `idx_gastos_fecha` (`fecha`),
  ADD KEY `idx_gastos_fecha_cat` (`fecha`,`categoria`);

--
-- Indices de la tabla `log_actividad`
--
ALTER TABLE `log_actividad`
  ADD PRIMARY KEY (`id`),
  ADD KEY `usuario_id` (`usuario_id`);

--
-- Indices de la tabla `movimientos_caja`
--
ALTER TABLE `movimientos_caja`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_movimientos_fecha` (`fecha`);

--
-- Indices de la tabla `otros_cobros`
--
ALTER TABLE `otros_cobros`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_otros_cobros_curso` (`curso_nombre`);

--
-- Indices de la tabla `pagos_casilleros`
--
ALTER TABLE `pagos_casilleros`
  ADD PRIMARY KEY (`id`),
  ADD KEY `casillero_id` (`casillero_id`);

--
-- Indices de la tabla `usuarios`
--
ALTER TABLE `usuarios`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `username` (`username`);

--
-- AUTO_INCREMENT de las tablas volcadas
--

--
-- AUTO_INCREMENT de la tabla `aportes`
--
ALTER TABLE `aportes`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT de la tabla `casilleros`
--
ALTER TABLE `casilleros`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=37;

--
-- AUTO_INCREMENT de la tabla `configuracion`
--
ALTER TABLE `configuracion`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=9;

--
-- AUTO_INCREMENT de la tabla `cursos`
--
ALTER TABLE `cursos`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=14;

--
-- AUTO_INCREMENT de la tabla `estudiantes`
--
ALTER TABLE `estudiantes`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=586;

--
-- AUTO_INCREMENT de la tabla `eventos`
--
ALTER TABLE `eventos`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT de la tabla `gastos`
--
ALTER TABLE `gastos`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=3;

--
-- AUTO_INCREMENT de la tabla `log_actividad`
--
ALTER TABLE `log_actividad`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=6;

--
-- AUTO_INCREMENT de la tabla `movimientos_caja`
--
ALTER TABLE `movimientos_caja`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=4;

--
-- AUTO_INCREMENT de la tabla `otros_cobros`
--
ALTER TABLE `otros_cobros`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT de la tabla `pagos_casilleros`
--
ALTER TABLE `pagos_casilleros`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT de la tabla `usuarios`
--
ALTER TABLE `usuarios`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=2;

--
-- Restricciones para tablas volcadas
--

--
-- Filtros para la tabla `aportes`
--
ALTER TABLE `aportes`
  ADD CONSTRAINT `aportes_ibfk_1` FOREIGN KEY (`curso_id`) REFERENCES `cursos` (`id`) ON DELETE SET NULL;

--
-- Filtros para la tabla `estudiantes`
--
ALTER TABLE `estudiantes`
  ADD CONSTRAINT `estudiantes_ibfk_1` FOREIGN KEY (`curso_id`) REFERENCES `cursos` (`id`) ON DELETE CASCADE;

--
-- Filtros para la tabla `log_actividad`
--
ALTER TABLE `log_actividad`
  ADD CONSTRAINT `log_actividad_ibfk_1` FOREIGN KEY (`usuario_id`) REFERENCES `usuarios` (`id`) ON DELETE SET NULL;

--
-- Filtros para la tabla `pagos_casilleros`
--
ALTER TABLE `pagos_casilleros`
  ADD CONSTRAINT `pagos_casilleros_ibfk_1` FOREIGN KEY (`casillero_id`) REFERENCES `casilleros` (`id`) ON DELETE CASCADE;
COMMIT;

/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
