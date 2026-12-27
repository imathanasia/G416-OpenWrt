'use strict';
'require view';

return view.extend({
	title: _('G416 LED / GPIO map'),
	render: function() {
		return '<iframe src="/ledmap.html" style="width:100%;height:calc(100vh - 160px);border:0;background:#0b0f16"></iframe>';
	},
	handleSaveApply: null,
	handleSave: null,
	handleReset: null
});
