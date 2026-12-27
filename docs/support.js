(function () {
  'use strict';

  var form = document.getElementById('support-form');
  if (!form) return;

  var fields = {
    name: document.getElementById('sf-name'),
    email: document.getElementById('sf-email'),
    topic: document.getElementById('sf-topic'),
    device: document.getElementById('sf-device'),
    message: document.getElementById('sf-message'),
    consent: document.getElementById('sf-consent'),
    honeypot: document.getElementById('sf-website')
  };

  var errors = {
    name: document.getElementById('sf-name-error'),
    email: document.getElementById('sf-email-error'),
    message: document.getElementById('sf-message-error'),
    consent: document.getElementById('sf-consent-error')
  };

  var status = document.getElementById('sf-status');

  function setError(key, message) {
    if (errors[key]) errors[key].textContent = message || '';
    if (fields[key]) {
      if (message) fields[key].setAttribute('aria-invalid', 'true');
      else fields[key].removeAttribute('aria-invalid');
    }
  }

  function clearStatus() {
    if (!status) return;
    status.textContent = '';
    status.classList.remove('is-error');
  }

  function validateField(key) {
    if (key === 'name') {
      var name = fields.name.value.trim();
      if (name.length < 2) {
        setError('name', 'Escribe tu nombre (al menos 2 caracteres).');
        return false;
      }
      setError('name', '');
      return true;
    }
    if (key === 'email') {
      var email = fields.email.value.trim();
      var emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
      if (!emailPattern.test(email)) {
        setError('email', 'Introduce un correo electrónico válido.');
        return false;
      }
      setError('email', '');
      return true;
    }
    if (key === 'message') {
      var message = fields.message.value.trim();
      if (message.length < 10) {
        setError('message', 'Cuéntanos un poco más (mínimo 10 caracteres).');
        return false;
      }
      setError('message', '');
      return true;
    }
    if (key === 'consent') {
      if (!fields.consent.checked) {
        setError('consent', 'Debes aceptar la Política de Privacidad para continuar.');
        return false;
      }
      setError('consent', '');
      return true;
    }
    return true;
  }

  fields.name.addEventListener('input', function () { validateField('name'); clearStatus(); });
  fields.email.addEventListener('input', function () { validateField('email'); clearStatus(); });
  fields.message.addEventListener('input', function () { validateField('message'); clearStatus(); });
  fields.consent.addEventListener('change', function () { validateField('consent'); clearStatus(); });

  form.addEventListener('submit', function (event) {
    event.preventDefault();
    clearStatus();

    // Anti-bot honeypot: silently ignore automated submissions
    if (fields.honeypot && fields.honeypot.value.trim() !== '') {
      return;
    }

    var valid = true;
    ['name', 'email', 'message', 'consent'].forEach(function (key) {
      if (!validateField(key)) valid = false;
    });

    if (!valid) {
      var firstInvalid = form.querySelector('[aria-invalid="true"]');
      if (firstInvalid) firstInvalid.focus();
      return;
    }

    var name = fields.name.value.trim();
    var email = fields.email.value.trim();
    var topic = fields.topic.value;
    var device = fields.device.value.trim();
    var message = fields.message.value.trim();

    var subject = '[Infiltrado] ' + topic + ' — ' + name;
    var bodyLines = [
      'Nombre: ' + name,
      'Correo electrónico: ' + email,
      'Motivo: ' + topic
    ];
    if (device) bodyLines.push('Dispositivo y versión de iOS: ' + device);
    bodyLines.push('', 'Mensaje:', message, '', 'He leído y acepto la Política de Privacidad y consiento el tratamiento de mis datos para atender esta consulta.');

    var mailto = 'mailto:contact@everfolkstudio.es'
      + '?subject=' + encodeURIComponent(subject)
      + '&body=' + encodeURIComponent(bodyLines.join('\n'));

    window.location.href = mailto;

    if (status) {
      status.textContent = 'Se ha abierto tu aplicación de correo con la consulta preparada. Si no se abre, escríbenos directamente a contact@everfolkstudio.es.';
      status.classList.remove('is-error');
    }
  });
})();
