package com.pinbuttonmaker.db;

import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.Locale;

public class DatabaseManager {
    private static final String SQLITE_DRIVER = "org.sqlite.JDBC";
    private static final Path DATABASE_PATH = resolveDatabasePath();

    private final String jdbcUrl;
    private boolean available;
    private String statusMessage;

    public DatabaseManager() {
        this.jdbcUrl = "jdbc:sqlite:" + DATABASE_PATH.toAbsolutePath().toString();
        this.available = false;
        this.statusMessage = "Database is not initialized.";

        //prepare the sqlite file and tables when the app starts.
        initialize();
    }

    public static Path getDatabasePath() {
        return DATABASE_PATH;
    }

    public static Path resolveDatabasePath() {
        // 1. Explicit property or environment variable
        String customPath = System.getProperty("pincraft.db.path");
        if (customPath == null || customPath.isBlank()) {
            customPath = System.getenv("PINCRAFT_DB_PATH");
        }
        if (customPath != null && !customPath.isBlank()) {
            return Path.of(customPath).toAbsolutePath().normalize();
        }

        // 2. Check current working directory if safe (not System32 / Windows system folder)
        try {
            Path cwd = Path.of(".").toAbsolutePath().normalize();
            if (isSafeDirectory(cwd)) {
                Path localDb = cwd.resolve("data").resolve("pincraft.db");
                if (Files.exists(localDb) || (Files.exists(cwd.resolve("data")) && isWritableDirectory(cwd.resolve("data")))) {
                    return localDb;
                }
            }
        } catch (Exception ignored) {
        }

        // 3. Check application / executable root directory
        try {
            Path appDir = getApplicationDirectory();
            if (appDir != null && isSafeDirectory(appDir)) {
                Path appDb = appDir.resolve("data").resolve("pincraft.db");
                if (Files.exists(appDb) || isWritableDirectory(appDir)) {
                    return appDb.toAbsolutePath().normalize();
                }
            }
        } catch (Exception ignored) {
        }

        // 4. Default user AppData / home directory fallback (always safe and writable)
        return getUserAppDataPath("data", "pincraft.db");
    }

    public static Path getApplicationDirectory() {
        try {
            Path codeSourcePath = Path.of(
                DatabaseManager.class.getProtectionDomain().getCodeSource().getLocation().toURI()
            ).toAbsolutePath().normalize();

            if (Files.isRegularFile(codeSourcePath)) {
                Path parent = codeSourcePath.getParent();
                if (parent != null && parent.getFileName() != null && "app".equalsIgnoreCase(parent.getFileName().toString())) {
                    Path appRoot = parent.getParent();
                    if (appRoot != null) {
                        return appRoot;
                    }
                }
                return parent != null ? parent : Path.of(".");
            }
            return codeSourcePath;
        } catch (Exception e) {
            return Path.of(".");
        }
    }

    public static boolean isSafeDirectory(Path path) {
        if (path == null) {
            return false;
        }
        String str = path.toAbsolutePath().toString().toLowerCase(Locale.ENGLISH);
        return !str.contains("windows\\system32")
            && !str.contains("windows\\syswow64")
            && !str.startsWith("c:\\windows")
            && !str.startsWith("/bin")
            && !str.startsWith("/usr")
            && !str.startsWith("/sbin");
    }

    private static boolean isWritableDirectory(Path path) {
        try {
            if (!Files.exists(path)) {
                Files.createDirectories(path);
            }
            return Files.isWritable(path);
        } catch (Exception e) {
            return false;
        }
    }

    public static Path getUserAppDataPath(String... subPaths) {
        String appData = System.getenv("APPDATA");
        Path base;
        if (appData != null && !appData.isBlank()) {
            base = Path.of(appData).resolve("PinCraft");
        } else {
            base = Path.of(System.getProperty("user.home", ".")).resolve(".pincraft");
        }
        for (String sub : subPaths) {
            base = base.resolve(sub);
        }
        return base.toAbsolutePath().normalize();
    }

    private void initialize() {
        try {
            Files.createDirectories(DATABASE_PATH.getParent());
            Class.forName(SQLITE_DRIVER);

            try (Connection connection = openConnection(); Statement statement = connection.createStatement()) {
                //store registered users here.
                statement.executeUpdate(
                    "CREATE TABLE IF NOT EXISTS users ("
                        + "id INTEGER PRIMARY KEY AUTOINCREMENT, "
                        + "email TEXT NOT NULL UNIQUE, "
                        + "password_hash TEXT NOT NULL, "
                        + "created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP"
                        + ")"
                );

                //store one-time reset codes for forgot password.
                statement.executeUpdate(
                    "CREATE TABLE IF NOT EXISTS password_reset_codes ("
                        + "id INTEGER PRIMARY KEY AUTOINCREMENT, "
                        + "user_id INTEGER NOT NULL, "
                        + "code_hash TEXT NOT NULL, "
                        + "expires_at TEXT NOT NULL, "
                        + "created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP, "
                        + "FOREIGN KEY(user_id) REFERENCES users(id) ON DELETE CASCADE"
                        + ")"
                );

                //store one row per saved project.
                statement.executeUpdate(
                    "CREATE TABLE IF NOT EXISTS projects ("
                        + "id TEXT PRIMARY KEY, "
                        + "user_id INTEGER NOT NULL, "
                        + "name TEXT NOT NULL, "
                        + "button_diameter_mm REAL NOT NULL, "
                        + "background_argb INTEGER NOT NULL, "
                        + "created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP, "
                        + "updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP, "
                        + "FOREIGN KEY(user_id) REFERENCES users(id) ON DELETE CASCADE"
                        + ")"
                );

                //store every layer that belongs to a saved project.
                statement.executeUpdate(
                    "CREATE TABLE IF NOT EXISTS project_layers ("
                        + "id INTEGER PRIMARY KEY AUTOINCREMENT, "
                        + "project_id TEXT NOT NULL, "
                        + "layer_order INTEGER NOT NULL, "
                        + "layer_name TEXT NOT NULL, "
                        + "layer_kind TEXT NOT NULL, "
                        + "visible INTEGER NOT NULL, "
                        + "text_content TEXT, "
                        + "text_color_argb INTEGER, "
                        + "font_family TEXT, "
                        + "font_size INTEGER NOT NULL, "
                        + "text_offset_x INTEGER NOT NULL, "
                        + "text_offset_y INTEGER NOT NULL, "
                        + "size_percent INTEGER NOT NULL, "
                        + "rotation_degrees INTEGER NOT NULL, "
                        + "stretch_percent INTEGER NOT NULL, "
                        + "transparency_percent INTEGER NOT NULL, "
                        + "bend_percent INTEGER NOT NULL, "
                        + "photo_image BLOB, "
                        + "photo_offset_x INTEGER NOT NULL, "
                        + "photo_offset_y INTEGER NOT NULL, "
                        + "photo_scale_percent INTEGER NOT NULL, "
                        + "crop_applied INTEGER NOT NULL, "
                        + "crop_x INTEGER NOT NULL, "
                        + "crop_y INTEGER NOT NULL, "
                        + "crop_width INTEGER NOT NULL, "
                        + "crop_height INTEGER NOT NULL, "
                        + "FOREIGN KEY(project_id) REFERENCES projects(id) ON DELETE CASCADE"
                        + ")"
                );

                statement.executeUpdate("CREATE INDEX IF NOT EXISTS idx_password_reset_codes_user ON password_reset_codes(user_id)");
                statement.executeUpdate("CREATE INDEX IF NOT EXISTS idx_projects_user_updated ON projects(user_id, updated_at)");
                statement.executeUpdate("CREATE INDEX IF NOT EXISTS idx_project_layers_project_order ON project_layers(project_id, layer_order)");
            }

            available = true;
            statusMessage = "SQLite database ready at " + DATABASE_PATH;
        } catch (ClassNotFoundException exception) {
            available = false;
            statusMessage = "SQLite JDBC driver not found. Add sqlite-jdbc.jar to the project classpath.";
        } catch (Exception exception) {
            available = false;
            statusMessage = "Database initialization failed: " + exception.getMessage();
        }
    }

    public Connection openConnection() throws SQLException {
        Connection connection = DriverManager.getConnection(jdbcUrl);
        try (Statement statement = connection.createStatement()) {
            //enforce foreign key rules in sqlite for every connection.
            statement.execute("PRAGMA foreign_keys = ON");
        }
        return connection;
    }

    public boolean isAvailable() {
        return available;
    }

    public String getStatusMessage() {
        return statusMessage;
    }

    public String getJdbcUrl() {
        return jdbcUrl;
    }
}
