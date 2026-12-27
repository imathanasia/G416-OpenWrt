'use strict';
'require view';

return view.extend({
	title: _('UnTangled'),
	render: function() {
		return '<iframe src="/untangled/" style="width:100%;height:calc(100vh - 160px);border:0;background:#0b0f16"></iframe>';
	},
	handleSaveApply: null,
	handleSave: null,
	handleReset: null
});
