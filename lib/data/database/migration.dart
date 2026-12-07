class Migration {
  static final List<String> tables = [
    '''
    CREATE TABLE users (
      uuid TEXT PRIMARY KEY NOT NULL,
      name TEXT NOT NULL,
      email TEXT NOT NULL UNIQUE,
      createdAt TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE transaction_categories (
      uuid TEXT PRIMARY KEY NOT NULL,
      name TEXT NOT NULL,
      type TEXT NOT NULL CHECK (type IN ('income', 'expense')),
      userUuid TEXT NOT NULL,
      createdAt TEXT NOT NULL,
      updatedAt TEXT NOT NULL,
      deletedAt TEXT,
      syncStatus TEXT NOT NULL DEFAULT 'pending'
        CHECK (syncStatus IN ('pending', 'synced', 'rejected')),
      synchronizedAt TEXT,
      syncMessage TEXT,

      FOREIGN KEY (userUuid) REFERENCES users(uuid),

      UNIQUE (uuid, userUuid)
    )
    ''',
    '''
    CREATE TABLE transactions (
      uuid TEXT PRIMARY KEY NOT NULL,
      description TEXT,
      amount INTEGER NOT NULL CHECK (amount > 0),
      date TEXT NOT NULL,
      type TEXT NOT NULL CHECK (type IN ('income', 'expense')),
      categoryUuid TEXT NOT NULL,
      userUuid TEXT NOT NULL,
      createdAt TEXT NOT NULL,
      updatedAt TEXT NOT NULL,
      deletedAt TEXT,
      syncStatus TEXT NOT NULL DEFAULT 'pending'
        CHECK (syncStatus IN ('pending', 'synced', 'rejected')),
      synchronizedAt TEXT,
      syncMessage TEXT,

      FOREIGN KEY (userUuid)
        REFERENCES users(uuid),

      FOREIGN KEY (categoryUuid, userUuid)
        REFERENCES transaction_categories(uuid, userUuid)
    )
    ''',
    '''
    CREATE TABLE products (
      uuid TEXT PRIMARY KEY NOT NULL,
      name TEXT NOT NULL,
      description TEXT,
      unit TEXT NOT NULL,
      userUuid TEXT NOT NULL,
      createdAt TEXT NOT NULL,
      updatedAt TEXT NOT NULL,
      deletedAt TEXT,
      syncStatus TEXT NOT NULL DEFAULT 'pending'
        CHECK (syncStatus IN ('pending', 'synced', 'rejected')),
      synchronizedAt TEXT,
      syncMessage TEXT,

      FOREIGN KEY (userUuid) REFERENCES users(uuid),

      UNIQUE (uuid, userUuid)
    )
    ''',
    '''
    CREATE TABLE stock_movements (
      uuid TEXT PRIMARY KEY NOT NULL,
      productUuid TEXT NOT NULL,
      type TEXT NOT NULL CHECK (type IN ('entry', 'exit')),
      quantity REAL NOT NULL CHECK (quantity > 0),
      description TEXT,
      date TEXT NOT NULL,
      userUuid TEXT NOT NULL,
      createdAt TEXT NOT NULL,
      updatedAt TEXT NOT NULL,
      deletedAt TEXT,
      syncStatus TEXT NOT NULL DEFAULT 'pending'
        CHECK (syncStatus IN ('pending', 'synced', 'rejected')),
      synchronizedAt TEXT,
      syncMessage TEXT,

      FOREIGN KEY (userUuid)
        REFERENCES users(uuid),

      FOREIGN KEY (productUuid, userUuid)
        REFERENCES products(uuid, userUuid)
    )
    ''',
    syncCursors
  ];

  static final List<String> indexes = [
    '''
    CREATE INDEX idx_categories_user
    ON transaction_categories(userUuid)
    ''',
    '''
    CREATE INDEX idx_transactions_user
    ON transactions(userUuid)
    ''',
    '''
    CREATE INDEX idx_transactions_category
    ON transactions(categoryUuid)
    ''',
    '''
    CREATE INDEX idx_transactions_date
    ON transactions(date)
    ''',
    '''
    CREATE INDEX idx_products_user
    ON products(userUuid)
    ''',
    '''
    CREATE INDEX idx_stock_movements_user
    ON stock_movements(userUuid)
    ''',
    '''
    CREATE INDEX idx_stock_movements_product
    ON stock_movements(productUuid)
    ''',
    '''
    CREATE INDEX idx_categories_sync
    ON transaction_categories(syncStatus)
    ''',
    '''
    CREATE INDEX idx_transactions_sync
    ON transactions(syncStatus)
    ''',
    '''
    CREATE INDEX idx_products_sync
    ON products(syncStatus)
    ''',
    '''
    CREATE INDEX idx_stock_movements_sync
    ON stock_movements(syncStatus)
    ''',
  ];

  static const String syncCursors = '''
    CREATE TABLE sync_cursors (
      userUuid TEXT PRIMARY KEY NOT NULL,
      cursor TEXT,

      FOREIGN KEY (userUuid)
        REFERENCES users(uuid)
    )
  ''';
}