
document.addEventListener("DOMContentLoaded", () => {
	setTimeout(() => {
		const chat_container = document.getElementById('chat');
		const chat_interface = document.querySelector('div.bpChatContainer');
		
		chat_container.appendChild(chat_interface);
		
		let chat_open = false;
		
		const chat_btn = document.getElementById('bp-toggle-chat');
		const chat_img = document.getElementById('chat-img');
		
		const chat_root = document.getElementById('fab-root');
		const chat_head = chat_root.shadowRoot.querySelector('div.bpHeaderContentInfo');
		const chat_view = chat_root.shadowRoot.querySelector('div.bpMessageListViewport');
		const chat_box = chat_root.shadowRoot.querySelector('textarea.bpComposerInput');
		const chat_close = chat_root.shadowRoot.querySelector('div.bpHeaderContentActionsContainer > svg');
		const chat_emojis = chat_root.shadowRoot.querySelector('div.bpComposerEmojiPickerContainer');
		
		chat_btn.addEventListener("click", () => {
			setTimeout(() => {
				setChatButton();
			}, 0);
		});
		
		chat_close.addEventListener("click", () => {
			setChatButton();
		});
		
		function setChatButton() {
			chat_open = !chat_open;
			
			chat_btn.setAttribute('aria-expanded', chat_open);
			chat_img.setAttribute('alt', (chat_open ? 'Close chat' : 'Open chat'));
			
			if (chat_open) {
				chat_box.focus();
			}
			
			else {
				chat_btn.focus();
			}
		}
		
		const skip_link = document.createElement('a');
			skip_link.href = '#bp-toggle-chat';
			skip_link.innerHTML = 'Ask a question';
			skip_link.classList.add('chat-skip');
			
		skip_link.addEventListener('click', function(event) {
			event.preventDefault();
			chat_box.focus();
		});
		
		chat_head.appendChild(skip_link);
		
		chat_emojis.setAttribute('hidden','');
		
		const style = document.createElement('style');
			style.id = 'custom-bp-styles';
			style.textContent = `
/* show the message scrollbar */
.bpMessageListContainer {
	scrollbar-width: thin !important;
	scrollbar-color: #888888 #f1f1f1 !important;
}

/* visually hide the jump to question link */
a.chat-skip {
	clip-path: inset(100%);
	clip: rect(1px, 1px, 1px, 1px);
	height: 1px;
	overflow: hidden;
	position: absolute;
	white-space: nowrap;
	width: 1px;
}

/* hide app questions */
div.bpHitlCsat,
div.bpMessageContainer[data-direction='system'],
div.bpMessageContainer:has(.bpMessageBlocksButton) {
	display: none;
}
`;
		chat_root.shadowRoot.appendChild(style);
		
		/* aria tag all q/a in the chat viewport */
		
		const messages = chat_view.querySelectorAll('div.bpMessageContainer');
		
		for (let i = 0; i < messages.length; i++) {
			addChatMessageARIA(messages[i]);
		} 
		
		function addChatMessageARIA(elem) {
			if (elem.dataset.direction) {
				if (elem.dataset.direction === 'outgoing') {
					elem.setAttribute('role', 'region');
					elem.setAttribute('aria-label', 'Chat question');
				}
				else if (elem.dataset.direction === 'incoming') {
					elem.setAttribute('role', 'region');
					elem.setAttribute('aria-label', 'Chat response');
				}
			}
		}
		
		/* watch for new writes to the chat viewport */
		
		const observer = new MutationObserver((mutationsList) => {
			
			for (let mutation of mutationsList) {
				
				if (mutation.type === 'childList') {
				
					mutation.addedNodes.forEach((node) => {
						
						if (node.nodeType === Node.ELEMENT_NODE) {
						
							addChatMessageARIA(node);
							
							/* set to current */
							const ex_current = chat_view.querySelector('div[aria-current]');
							if (ex_current) {
								ex_current.removeAttribute('aria-current');
							}
							node.setAttribute('aria-current', 'true');
						}
					});
				}
			}
		});
		
		observer.observe(chat_view, { childList: true, subtree: true });

	}, 1000);
});
