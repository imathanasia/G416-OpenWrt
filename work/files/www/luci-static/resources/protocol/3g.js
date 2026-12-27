'use strict';
'require network';

return network.registerProtocol('3g', {
	getI18n: function() {
		return _('3G/LTE (pppd)');
	}
});
