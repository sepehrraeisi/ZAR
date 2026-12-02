/// Phone OTP challenges (Melipayamak SMS). Record API locked — hooks only.
/// Numbered below restore lineage tip `1793604800`.

migrate((app) => {
  app.save(
    new Collection({
      name: 'zar_otp_challenges',
      type: 'base',
      listRule: null,
      viewRule: null,
      createRule: null,
      updateRule: null,
      deleteRule: null,
      fields: [
        {
          name: 'id',
          type: 'text',
          required: true,
          primaryKey: true,
          autogeneratePattern: '[a-z0-9]{15}',
          pattern: '^[A-Za-z0-9_-]+$',
          min: 2,
          max: 255,
        },
        {
          name: 'phone',
          type: 'text',
          required: true,
          min: 10,
          max: 20,
        },
        {
          name: 'codeHash',
          type: 'text',
          required: true,
          min: 64,
          max: 64,
        },
        {
          name: 'expiresAt',
          type: 'date',
          required: true,
        },
        {
          name: 'attempts',
          type: 'number',
          required: false,
          min: 0,
          max: 20,
        },
        {
          name: 'requestIp',
          type: 'text',
          required: false,
          max: 64,
        },
        {
          name: 'consumedAt',
          type: 'date',
          required: false,
        },
        {
          name: 'created',
          type: 'autodate',
          onCreate: true,
          onUpdate: false,
        },
        {
          name: 'updated',
          type: 'autodate',
          onCreate: true,
          onUpdate: true,
        },
      ],
      indexes: [
        'CREATE INDEX idx_zar_otp_phone ON zar_otp_challenges (phone)',
        'CREATE INDEX idx_zar_otp_expires ON zar_otp_challenges (expiresAt)',
      ],
    }),
  );
}, (app) => {
  const collection = app.findCollectionByNameOrId('zar_otp_challenges');
  if (collection) {
    app.delete(collection);
  }
});
